package db

import (
	"bytes"
	"context"
	"fmt"
	"hash/crc32"
	"io/fs"
	"log/slog"
	"os/user"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Migrations are the Flyway-style "V<n>__<description>.sql" files. The runner keeps
// Flyway's own flyway_schema_history table (same columns, same CRC32 checksums), so a
// database migrated by the former Spring Boot backend is picked up as-is and only newer
// files are applied.

var fileName = regexp.MustCompile(`^V(\d+(?:[._]\d+)*)__(.+)\.sql$`)

type migration struct {
	version     string
	order       []int
	description string
	script      string
	sql         []byte
}

const migrateLockID = 7_314_115_001

func Migrate(ctx context.Context, pool *pgxpool.Pool, files fs.FS) error {
	migrations, err := load(files)
	if err != nil {
		return err
	}
	conn, err := pool.Acquire(ctx)
	if err != nil {
		return err
	}
	defer conn.Release()

	if _, err := conn.Exec(ctx, `select pg_advisory_lock($1)`, migrateLockID); err != nil {
		return err
	}
	defer conn.Exec(context.Background(), `select pg_advisory_unlock($1)`, migrateLockID) //nolint:errcheck

	if _, err := conn.Exec(ctx, `
		create table if not exists flyway_schema_history (
			installed_rank int not null,
			version varchar(50),
			description varchar(200) not null,
			type varchar(20) not null,
			script varchar(1000) not null,
			checksum int,
			installed_by varchar(100) not null,
			installed_on timestamp not null default now(),
			execution_time int not null,
			success boolean not null,
			constraint flyway_schema_history_pk primary key (installed_rank)
		);
		create index if not exists flyway_schema_history_s_idx on flyway_schema_history (success)`); err != nil {
		return fmt.Errorf("create flyway_schema_history: %w", err)
	}

	applied := map[string]int32{}
	rows, err := conn.Query(ctx, `select version, coalesce(checksum, 0), success from flyway_schema_history where version is not null`)
	if err != nil {
		return err
	}
	for rows.Next() {
		var version string
		var checksum int32
		var success bool
		if err := rows.Scan(&version, &checksum, &success); err != nil {
			rows.Close()
			return err
		}
		if !success {
			rows.Close()
			return fmt.Errorf("migration V%s failed earlier; fix the database and delete its flyway_schema_history row", version)
		}
		applied[version] = checksum
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return err
	}

	var rank int
	if err := conn.QueryRow(ctx, `select coalesce(max(installed_rank), 0) from flyway_schema_history`).Scan(&rank); err != nil {
		return err
	}
	installedBy := "backend"
	if u, err := user.Current(); err == nil {
		installedBy = u.Username
	}

	for _, m := range migrations {
		sum := checksum(m.sql)
		if prev, ok := applied[m.version]; ok {
			if prev != sum {
				slog.Warn("migration changed after it was applied", "version", m.version, "script", m.script)
			}
			continue
		}
		start := time.Now()
		rank++
		err := pgx.BeginFunc(ctx, conn, func(tx pgx.Tx) error {
			if _, err := tx.Exec(ctx, string(m.sql)); err != nil {
				return err
			}
			_, err := tx.Exec(ctx, `
				insert into flyway_schema_history
					(installed_rank, version, description, type, script, checksum, installed_by, execution_time, success)
				values ($1, $2, $3, 'SQL', $4, $5, $6, $7, true)`,
				rank, m.version, m.description, m.script, sum, installedBy, int(time.Since(start).Milliseconds()))
			return err
		})
		if err != nil {
			return fmt.Errorf("migration %s: %w", m.script, err)
		}
		slog.Info("applied migration", "script", m.script, "ms", time.Since(start).Milliseconds())
	}
	return nil
}

func load(files fs.FS) ([]migration, error) {
	entries, err := fs.ReadDir(files, ".")
	if err != nil {
		return nil, err
	}
	var out []migration
	for _, e := range entries {
		match := fileName.FindStringSubmatch(e.Name())
		if e.IsDir() || match == nil {
			continue
		}
		body, err := fs.ReadFile(files, e.Name())
		if err != nil {
			return nil, err
		}
		version := strings.ReplaceAll(match[1], "_", ".")
		var order []int
		for _, part := range strings.Split(version, ".") {
			n, _ := strconv.Atoi(part)
			order = append(order, n)
		}
		out = append(out, migration{
			version:     version,
			order:       order,
			description: strings.ReplaceAll(match[2], "_", " "),
			script:      e.Name(),
			sql:         body,
		})
	}
	sort.Slice(out, func(i, j int) bool { return less(out[i].order, out[j].order) })
	return out, nil
}

func less(a, b []int) bool {
	for i := 0; i < len(a) && i < len(b); i++ {
		if a[i] != b[i] {
			return a[i] < b[i]
		}
	}
	return len(a) < len(b)
}

// checksum reproduces Flyway's: CRC32 over every line without its line break, BOM dropped.
func checksum(body []byte) int32 {
	body = bytes.TrimPrefix(body, []byte("\xEF\xBB\xBF"))
	h := crc32.NewIEEE()
	for _, b := range body {
		if b != '\n' && b != '\r' {
			h.Write([]byte{b})
		}
	}
	return int32(h.Sum32())
}
