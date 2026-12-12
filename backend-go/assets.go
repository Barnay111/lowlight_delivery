// Package backend embeds the files the server ships with: the Flyway-style SQL migrations
// and the catalog photos served at /catalog/.
package backend

import (
	"embed"
	"io/fs"
)

//go:embed migrations/*.sql
var migrations embed.FS

//go:embed static/catalog
var static embed.FS

//go:embed static/qr/index.html
var tablePage []byte

// Migrations is the directory of V<n>__<name>.sql files.
func Migrations() fs.FS {
	sub, _ := fs.Sub(migrations, "migrations")
	return sub
}

// CatalogFiles holds the venue and dish photos.
func CatalogFiles() fs.FS {
	sub, _ := fs.Sub(static, "static/catalog")
	return sub
}

// TablePage is the guest menu opened by scanning a table's QR code (/t/<token>).
func TablePage() []byte { return tablePage }
