package store

import (
	"context"
	"time"

	"github.com/google/uuid"

	"lowlight/backend/internal/db"
)

// --- Favorites ----------------------------------------------------------------------------

func ListFavoriteCafeIDs(ctx context.Context, q db.DBTX, userID uuid.UUID) ([]uuid.UUID, error) {
	rows, err := q.Query(ctx, `select cafe_id from favorites where user_id = $1 order by created_at`, userID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []uuid.UUID
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		out = append(out, id)
	}
	return out, rows.Err()
}

// ToggleFavorite removes the favorite if present, otherwise adds it; returns the new state.
func ToggleFavorite(ctx context.Context, q db.DBTX, userID, cafeID uuid.UUID) (bool, error) {
	tag, err := q.Exec(ctx, `delete from favorites where user_id = $1 and cafe_id = $2`, userID, cafeID)
	if err != nil {
		return false, err
	}
	if tag.RowsAffected() > 0 {
		return false, nil
	}
	_, err = q.Exec(ctx, `insert into favorites (user_id, cafe_id) values ($1, $2) on conflict do nothing`, userID, cafeID)
	return err == nil, err
}

// --- Tables & reservations ----------------------------------------------------------------

const tableCols = `id, cafe_id, table_number, capacity, is_active, qr_token`

func scanTable(row interface{ Scan(...any) error }) (*RestaurantTable, error) {
	var t RestaurantTable
	if err := row.Scan(&t.ID, &t.CafeID, &t.TableNumber, &t.Capacity, &t.Active, &t.QRToken); err != nil {
		return nil, notFound(err)
	}
	return &t, nil
}

func queryTables(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*RestaurantTable, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*RestaurantTable
	for rows.Next() {
		t, err := scanTable(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, t)
	}
	return out, rows.Err()
}

// ListActiveTables orders tables naturally: "2" before "10", "A2" before "A10".
func ListActiveTables(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]*RestaurantTable, error) {
	return queryTables(ctx, q, `select `+tableCols+` from restaurant_tables where cafe_id = $1 and is_active
		order by length(table_number), table_number`, cafeID)
}

func GetTable(ctx context.Context, q db.DBTX, id uuid.UUID) (*RestaurantTable, error) {
	return scanTable(q.QueryRow(ctx, `select `+tableCols+` from restaurant_tables where id = $1`, id))
}

// GetActiveTableByToken resolves a scanned QR code; removed tables no longer resolve.
func GetActiveTableByToken(ctx context.Context, q db.DBTX, token string) (*RestaurantTable, error) {
	return scanTable(q.QueryRow(ctx, `select `+tableCols+` from restaurant_tables
		where qr_token = $1 and is_active`, token))
}

// ActiveTableNumberTaken: two live tables of one venue must not share a number.
func ActiveTableNumberTaken(ctx context.Context, q db.DBTX, cafeID uuid.UUID, number string, except *uuid.UUID) (bool, error) {
	var taken bool
	err := q.QueryRow(ctx, `select exists(select 1 from restaurant_tables
		where cafe_id = $1 and is_active and lower(table_number) = lower($2) and ($3::uuid is null or id <> $3))`,
		cafeID, number, except).Scan(&taken)
	return taken, err
}

func InsertTable(ctx context.Context, q db.DBTX, t *RestaurantTable) error {
	return q.QueryRow(ctx, `insert into restaurant_tables (cafe_id, table_number, capacity, is_active, qr_token)
		values ($1, $2, $3, true, $4) returning id`, t.CafeID, t.TableNumber, t.Capacity, t.QRToken).Scan(&t.ID)
}

func UpdateTable(ctx context.Context, q db.DBTX, t *RestaurantTable) error {
	_, err := q.Exec(ctx, `update restaurant_tables set table_number = $2, capacity = $3, is_active = $4, qr_token = $5
		where id = $1`, t.ID, t.TableNumber, t.Capacity, t.Active, t.QRToken)
	return err
}

const reservationCols = `id, cafe_id, table_id, user_id, customer_name, customer_phone, reservation_date,
	reservation_time, duration_minutes, guests_count, status, notes, created_at, updated_at`

func scanReservation(row interface{ Scan(...any) error }) (*Reservation, error) {
	var r Reservation
	err := row.Scan(&r.ID, &r.CafeID, &r.TableID, &r.UserID, &r.CustomerName, &r.CustomerPhone, &r.ReservationDate,
		&r.ReservationTime, &r.DurationMinutes, &r.GuestsCount, &r.Status, &r.Notes, &r.CreatedAt, &r.UpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &r, nil
}

func queryReservations(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*Reservation, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*Reservation
	for rows.Next() {
		r, err := scanReservation(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, r)
	}
	return out, rows.Err()
}

func GetReservation(ctx context.Context, q db.DBTX, id uuid.UUID) (*Reservation, error) {
	return scanReservation(q.QueryRow(ctx, `select `+reservationCols+` from reservations where id = $1`, id))
}

func ListReservationsByUser(ctx context.Context, q db.DBTX, userID uuid.UUID) ([]*Reservation, error) {
	return queryReservations(ctx, q, `select `+reservationCols+` from reservations where user_id = $1
		order by reservation_date desc, reservation_time desc`, userID)
}

// ListTableReservations returns the table's bookings on a day, excluding the given status;
// the table row is locked first so two parallel bookings cannot both pass the overlap check.
func ListTableReservations(ctx context.Context, q db.DBTX, tableID uuid.UUID, date time.Time, excludedStatus string) ([]*Reservation, error) {
	if _, err := q.Exec(ctx, `select 1 from restaurant_tables where id = $1 for update`, tableID); err != nil {
		return nil, err
	}
	return queryReservations(ctx, q, `select `+reservationCols+` from reservations
		where table_id = $1 and reservation_date = $2 and status <> $3`, tableID, date, excludedStatus)
}

func InsertReservation(ctx context.Context, q db.DBTX, r *Reservation) error {
	return q.QueryRow(ctx, `
		insert into reservations (cafe_id, table_id, user_id, customer_name, customer_phone, reservation_date,
			reservation_time, duration_minutes, guests_count, notes)
		values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
		returning id, status, created_at, updated_at`,
		r.CafeID, r.TableID, r.UserID, r.CustomerName, r.CustomerPhone, r.ReservationDate, r.ReservationTime,
		r.DurationMinutes, r.GuestsCount, r.Notes,
	).Scan(&r.ID, &r.Status, &r.CreatedAt, &r.UpdatedAt)
}

// --- Group orders -------------------------------------------------------------------------

func GetGroupOrder(ctx context.Context, q db.DBTX, id uuid.UUID) (*GroupOrder, error) {
	var g GroupOrder
	err := q.QueryRow(ctx, `select id, cafe_id, host_user_id, status, created_at, updated_at from group_orders
		where id = $1`, id).Scan(&g.ID, &g.CafeID, &g.HostUserID, &g.Status, &g.CreatedAt, &g.UpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &g, nil
}

func InsertGroupOrder(ctx context.Context, q db.DBTX, g *GroupOrder) error {
	return q.QueryRow(ctx, `insert into group_orders (cafe_id, host_user_id, status) values ($1, $2, 'active')
		returning id, status, created_at, updated_at`, g.CafeID, g.HostUserID).
		Scan(&g.ID, &g.Status, &g.CreatedAt, &g.UpdatedAt)
}

func SetGroupOrderStatus(ctx context.Context, q db.DBTX, id uuid.UUID, status string) error {
	_, err := q.Exec(ctx, `update group_orders set status = $2, updated_at = now() where id = $1`, id, status)
	return err
}

func ListGroupOrderItems(ctx context.Context, q db.DBTX, groupOrderID uuid.UUID) ([]*GroupOrderItem, error) {
	rows, err := q.Query(ctx, `select id, group_order_id, user_id, user_name, menu_item_id, quantity, created_at
		from group_order_items where group_order_id = $1 order by created_at`, groupOrderID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*GroupOrderItem
	for rows.Next() {
		var it GroupOrderItem
		if err := rows.Scan(&it.ID, &it.GroupOrderID, &it.UserID, &it.UserName, &it.MenuItemID, &it.Quantity, &it.CreatedAt); err != nil {
			return nil, err
		}
		out = append(out, &it)
	}
	return out, rows.Err()
}

func DeleteGroupOrderItem(ctx context.Context, q db.DBTX, groupOrderID, userID, menuItemID uuid.UUID) error {
	_, err := q.Exec(ctx, `delete from group_order_items where group_order_id = $1 and user_id = $2 and menu_item_id = $3`,
		groupOrderID, userID, menuItemID)
	return err
}

// UpsertGroupOrderItem sets one participant's quantity of one dish.
func UpsertGroupOrderItem(ctx context.Context, q db.DBTX, groupOrderID, userID, menuItemID uuid.UUID, userName string, quantity int32) error {
	tag, err := q.Exec(ctx, `update group_order_items set user_name = $4, quantity = $5, updated_at = now()
		where group_order_id = $1 and user_id = $2 and menu_item_id = $3`, groupOrderID, userID, menuItemID, userName, quantity)
	if err != nil || tag.RowsAffected() > 0 {
		return err
	}
	_, err = q.Exec(ctx, `insert into group_order_items (group_order_id, user_id, user_name, menu_item_id, quantity)
		values ($1, $2, $3, $4, $5)`, groupOrderID, userID, userName, menuItemID, quantity)
	return err
}
