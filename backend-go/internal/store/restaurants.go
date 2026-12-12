package store

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"lowlight/backend/internal/db"
)

const restaurantCols = `id, owner_id, name_kk, name_ru, name_en, description_kk, description_ru, description_en,
	image_url, image_key, banner_url, address, phone, city, rating, cuisine_tags, latitude, longitude,
	delivery_time_min, delivery_time_max, delivery_fee, minimum_order, free_delivery_threshold, is_open, status,
	slug, app_key, kaspi_link, moderation_status, requisites_url, is_delivery_enabled, is_pickup_enabled,
	is_booking_enabled, is_certificates_enabled, iiko_enabled, iiko_api_login, iiko_organization_id,
	iiko_terminal_group_id, iiko_delivery_order_type_id, iiko_pickup_order_type_id, iiko_cash_payment_type_id,
	iiko_card_payment_type_id, created_at, updated_at, has_own_couriers`

func scanRestaurant(row pgx.Row) (*Restaurant, error) {
	var r Restaurant
	err := row.Scan(&r.ID, &r.OwnerID, &r.NameKk, &r.NameRu, &r.NameEn, &r.DescriptionKk, &r.DescriptionRu,
		&r.DescriptionEn, &r.ImageURL, &r.ImageKey, &r.BannerURL, &r.Address, &r.Phone, &r.City, &r.Rating,
		&r.CuisineTags, &r.Latitude, &r.Longitude, &r.DeliveryTimeMin, &r.DeliveryTimeMax, &r.DeliveryFee,
		&r.MinimumOrder, &r.FreeDeliveryThreshold, &r.Open, &r.Status, &r.Slug, &r.AppKey, &r.KaspiLink,
		&r.ModerationStatus, &r.RequisitesURL, &r.DeliveryEnabled, &r.PickupEnabled, &r.BookingEnabled,
		&r.CertificatesEnabled, &r.IikoEnabled, &r.IikoAPILogin, &r.IikoOrganizationID, &r.IikoTerminalGroupID,
		&r.IikoDeliveryOrderTypeID, &r.IikoPickupOrderTypeID, &r.IikoCashPaymentTypeID, &r.IikoCardPaymentTypeID,
		&r.CreatedAt, &r.UpdatedAt, &r.OwnCouriers)
	if err != nil {
		return nil, notFound(err)
	}
	if r.CuisineTags == nil {
		r.CuisineTags = []string{}
	}
	return &r, nil
}

func queryRestaurants(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*Restaurant, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*Restaurant
	for rows.Next() {
		r, err := scanRestaurant(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, r)
	}
	return out, rows.Err()
}

func GetRestaurant(ctx context.Context, q db.DBTX, id uuid.UUID) (*Restaurant, error) {
	return scanRestaurant(q.QueryRow(ctx, `select `+restaurantCols+` from restaurants where id = $1`, id))
}

// GetRestaurantByOwner is "the restaurant the caller manages" for every staff endpoint.
func GetRestaurantByOwner(ctx context.Context, q db.DBTX, ownerID uuid.UUID) (*Restaurant, error) {
	return scanRestaurant(q.QueryRow(ctx,
		`select `+restaurantCols+` from restaurants where owner_id = $1 order by created_at limit 1`, ownerID))
}

func ListOpenRestaurantsByRating(ctx context.Context, q db.DBTX) ([]*Restaurant, error) {
	return queryRestaurants(ctx, q,
		`select `+restaurantCols+` from restaurants where status = 'open' order by rating desc`)
}

// SearchRestaurants filters open venues by name (any language), city and cuisine tag.
func SearchRestaurants(ctx context.Context, q db.DBTX, query, city, tag string) ([]*Restaurant, error) {
	return queryRestaurants(ctx, q, `
		select `+restaurantCols+` from restaurants r
		where r.status = 'open'
		  and ($1 = '' or lower(r.name_ru) like '%' || lower($1) || '%'
		               or lower(r.name_kk) like '%' || lower($1) || '%'
		               or lower(r.name_en) like '%' || lower($1) || '%')
		  and ($2 = '' or r.city = $2)
		  and ($3 = '' or r.cuisine_tags @> array[$3::text])
		order by r.rating desc nulls last`, query, city, tag)
}

func ListSiblingBranches(ctx context.Context, q db.DBTX, ownerID, excludeID uuid.UUID) ([]*Restaurant, error) {
	return queryRestaurants(ctx, q, `select `+restaurantCols+` from restaurants
		where owner_id = $1 and status = 'open' and id <> $2`, ownerID, excludeID)
}

func ListRestaurantsByIDs(ctx context.Context, q db.DBTX, ids []uuid.UUID) ([]*Restaurant, error) {
	if len(ids) == 0 {
		return nil, nil
	}
	return queryRestaurants(ctx, q, `select `+restaurantCols+` from restaurants where id = any($1)`, ids)
}

func InsertRestaurant(ctx context.Context, q db.DBTX, r *Restaurant) error {
	if r.CuisineTags == nil {
		r.CuisineTags = []string{}
	}
	return q.QueryRow(ctx, `
		insert into restaurants (owner_id, name_kk, name_ru, address, phone, city, requisites_url, moderation_status,
			status, is_open, cuisine_tags)
		values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
		returning `+restaurantCols,
		r.OwnerID, r.NameKk, r.NameRu, r.Address, r.Phone, r.City, r.RequisitesURL, r.ModerationStatus,
		r.Status, r.Open, r.CuisineTags,
	).Scan(&r.ID, &r.OwnerID, &r.NameKk, &r.NameRu, &r.NameEn, &r.DescriptionKk, &r.DescriptionRu,
		&r.DescriptionEn, &r.ImageURL, &r.ImageKey, &r.BannerURL, &r.Address, &r.Phone, &r.City, &r.Rating,
		&r.CuisineTags, &r.Latitude, &r.Longitude, &r.DeliveryTimeMin, &r.DeliveryTimeMax, &r.DeliveryFee,
		&r.MinimumOrder, &r.FreeDeliveryThreshold, &r.Open, &r.Status, &r.Slug, &r.AppKey, &r.KaspiLink,
		&r.ModerationStatus, &r.RequisitesURL, &r.DeliveryEnabled, &r.PickupEnabled, &r.BookingEnabled,
		&r.CertificatesEnabled, &r.IikoEnabled, &r.IikoAPILogin, &r.IikoOrganizationID, &r.IikoTerminalGroupID,
		&r.IikoDeliveryOrderTypeID, &r.IikoPickupOrderTypeID, &r.IikoCashPaymentTypeID, &r.IikoCardPaymentTypeID,
		&r.CreatedAt, &r.UpdatedAt, &r.OwnCouriers)
}

func SetRestaurantOwnCouriers(ctx context.Context, q db.DBTX, id uuid.UUID, own bool) error {
	_, err := q.Exec(ctx, `update restaurants set has_own_couriers = $2, updated_at = $3 where id = $1`, id, own, time.Now())
	return err
}

func SetRestaurantOpen(ctx context.Context, q db.DBTX, id uuid.UUID, open bool, status string) error {
	_, err := q.Exec(ctx, `update restaurants set is_open = $2, status = $3, updated_at = $4 where id = $1`,
		id, open, status, time.Now())
	return err
}

func SetRestaurantModeration(ctx context.Context, q db.DBTX, id uuid.UUID, status string) error {
	_, err := q.Exec(ctx, `update restaurants set moderation_status = $2, updated_at = $3 where id = $1`,
		id, status, time.Now())
	return err
}

func UpdateRestaurantIiko(ctx context.Context, q db.DBTX, r *Restaurant) error {
	_, err := q.Exec(ctx, `
		update restaurants set iiko_enabled = $2, iiko_api_login = $3, iiko_organization_id = $4,
			iiko_terminal_group_id = $5, iiko_delivery_order_type_id = $6, iiko_pickup_order_type_id = $7,
			iiko_cash_payment_type_id = $8, iiko_card_payment_type_id = $9, updated_at = $10
		where id = $1`,
		r.ID, r.IikoEnabled, r.IikoAPILogin, r.IikoOrganizationID, r.IikoTerminalGroupID, r.IikoDeliveryOrderTypeID,
		r.IikoPickupOrderTypeID, r.IikoCashPaymentTypeID, r.IikoCardPaymentTypeID, time.Now())
	return err
}

// --- Working hours ------------------------------------------------------------------------

func scanWorkingHours(rows pgx.Rows) ([]WorkingHours, error) {
	defer rows.Close()
	out := []WorkingHours{}
	for rows.Next() {
		var h WorkingHours
		if err := rows.Scan(&h.ID, &h.CafeID, &h.DayOfWeek, &h.OpenTime, &h.CloseTime, &h.DayOff); err != nil {
			return nil, err
		}
		out = append(out, h)
	}
	return out, rows.Err()
}

func ListWorkingHours(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]WorkingHours, error) {
	rows, err := q.Query(ctx, `select id, cafe_id, day_of_week, open_time, close_time, is_day_off
		from working_hours where cafe_id = $1 order by day_of_week`, cafeID)
	if err != nil {
		return nil, err
	}
	return scanWorkingHours(rows)
}

// ListWorkingHoursFor loads hours for many venues in one query (list screens).
func ListWorkingHoursFor(ctx context.Context, q db.DBTX, cafeIDs []uuid.UUID) (map[uuid.UUID][]WorkingHours, error) {
	out := map[uuid.UUID][]WorkingHours{}
	if len(cafeIDs) == 0 {
		return out, nil
	}
	rows, err := q.Query(ctx, `select id, cafe_id, day_of_week, open_time, close_time, is_day_off
		from working_hours where cafe_id = any($1) order by day_of_week`, cafeIDs)
	if err != nil {
		return nil, err
	}
	all, err := scanWorkingHours(rows)
	if err != nil {
		return nil, err
	}
	for _, h := range all {
		out[h.CafeID] = append(out[h.CafeID], h)
	}
	return out, nil
}

// UpsertWorkingHours sets one day's hours (unique per venue and day).
func UpsertWorkingHours(ctx context.Context, q db.DBTX, h WorkingHours) error {
	_, err := q.Exec(ctx, `
		insert into working_hours (cafe_id, day_of_week, open_time, close_time, is_day_off)
		values ($1, $2, $3, $4, $5)
		on conflict (cafe_id, day_of_week)
		do update set open_time = excluded.open_time, close_time = excluded.close_time, is_day_off = excluded.is_day_off`,
		h.CafeID, h.DayOfWeek, h.OpenTime, h.CloseTime, h.DayOff)
	return err
}
