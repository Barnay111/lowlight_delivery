package store

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"lowlight/backend/internal/db"
)

// --- Categories ---------------------------------------------------------------------------

const categoryCols = `id, cafe_id, name_kk, name_ru, name_en, icon_url, sort_order, home_visible, is_active, created_at`

func scanCategory(row pgx.Row) (*Category, error) {
	var c Category
	err := row.Scan(&c.ID, &c.CafeID, &c.NameKk, &c.NameRu, &c.NameEn, &c.IconURL, &c.SortOrder, &c.HomeVisible,
		&c.Active, &c.CreatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &c, nil
}

func queryCategories(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*Category, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*Category
	for rows.Next() {
		c, err := scanCategory(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, c)
	}
	return out, rows.Err()
}

func GetCategory(ctx context.Context, q db.DBTX, id uuid.UUID) (*Category, error) {
	return scanCategory(q.QueryRow(ctx, `select `+categoryCols+` from categories where id = $1`, id))
}

func ListActiveCategories(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]*Category, error) {
	return queryCategories(ctx, q, `select `+categoryCols+` from categories
		where cafe_id = $1 and is_active order by sort_order`, cafeID)
}

func ListAllCategories(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]*Category, error) {
	return queryCategories(ctx, q, `select `+categoryCols+` from categories where cafe_id = $1 order by sort_order`, cafeID)
}

func ListGlobalCategories(ctx context.Context, q db.DBTX) ([]*Category, error) {
	return queryCategories(ctx, q, `select `+categoryCols+` from categories
		where cafe_id is null and is_active order by sort_order`)
}

func InsertCategory(ctx context.Context, q db.DBTX, c *Category) error {
	sortOrder := int32(0)
	if c.SortOrder != nil {
		sortOrder = *c.SortOrder
	}
	c.SortOrder = &sortOrder
	return q.QueryRow(ctx, `
		insert into categories (cafe_id, name_kk, name_ru, name_en, icon_url, sort_order, home_visible, is_active)
		values ($1, $2, $3, $4, $5, $6, $7, $8) returning id, created_at`,
		c.CafeID, c.NameKk, c.NameRu, c.NameEn, c.IconURL, sortOrder, c.HomeVisible, c.Active,
	).Scan(&c.ID, &c.CreatedAt)
}

func UpdateCategory(ctx context.Context, q db.DBTX, c *Category) error {
	_, err := q.Exec(ctx, `update categories set name_kk = $2, name_ru = $3, name_en = $4, icon_url = $5,
		sort_order = $6, is_active = $7 where id = $1`,
		c.ID, c.NameKk, c.NameRu, c.NameEn, c.IconURL, c.SortOrder, c.Active)
	return err
}

func DeleteCategory(ctx context.Context, q db.DBTX, id uuid.UUID) error {
	_, err := q.Exec(ctx, `delete from categories where id = $1`, id)
	return err
}

// --- Menu items ---------------------------------------------------------------------------

const menuItemCols = `id, cafe_id, category_id, name_kk, name_ru, name_en, description_kk, description_ru,
	description_en, image_url, image_key, price, original_price, is_available, is_popular, is_stop_list,
	preparation_time, rating_percentage, reviews_count, tag_badge, sort_order, iiko_item_id, created_at, updated_at`

func scanMenuItem(row pgx.Row) (*MenuItem, error) {
	var m MenuItem
	err := row.Scan(&m.ID, &m.CafeID, &m.CategoryID, &m.NameKk, &m.NameRu, &m.NameEn, &m.DescriptionKk,
		&m.DescriptionRu, &m.DescriptionEn, &m.ImageURL, &m.ImageKey, &m.Price, &m.OriginalPrice, &m.Available,
		&m.Popular, &m.StopList, &m.PreparationTime, &m.RatingPercentage, &m.ReviewsCount, &m.TagBadge,
		&m.SortOrder, &m.IikoItemID, &m.CreatedAt, &m.UpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &m, nil
}

func queryMenuItems(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*MenuItem, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*MenuItem
	for rows.Next() {
		m, err := scanMenuItem(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, m)
	}
	return out, rows.Err()
}

func GetMenuItem(ctx context.Context, q db.DBTX, id uuid.UUID) (*MenuItem, error) {
	return scanMenuItem(q.QueryRow(ctx, `select `+menuItemCols+` from menu_items where id = $1`, id))
}

func ListMenuItemsByCafe(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]*MenuItem, error) {
	return queryMenuItems(ctx, q, `select `+menuItemCols+` from menu_items where cafe_id = $1 order by sort_order`, cafeID)
}

func ListPopularMenuItems(ctx context.Context, q db.DBTX, limit int) ([]*MenuItem, error) {
	return queryMenuItems(ctx, q, `select `+menuItemCols+` from menu_items
		where is_available and not is_stop_list order by created_at desc limit $1`, limit)
}

// MenuItemsByID loads many items keyed by id.
func MenuItemsByID(ctx context.Context, q db.DBTX, ids []uuid.UUID) (map[uuid.UUID]*MenuItem, error) {
	out := map[uuid.UUID]*MenuItem{}
	if len(ids) == 0 {
		return out, nil
	}
	items, err := queryMenuItems(ctx, q, `select `+menuItemCols+` from menu_items where id = any($1)`, ids)
	if err != nil {
		return nil, err
	}
	for _, m := range items {
		out[m.ID] = m
	}
	return out, nil
}

func InsertMenuItem(ctx context.Context, q db.DBTX, m *MenuItem) error {
	if m.PreparationTime == nil {
		v := int32(15)
		m.PreparationTime = &v
	}
	if m.SortOrder == nil {
		v := int32(0)
		m.SortOrder = &v
	}
	return q.QueryRow(ctx, `
		insert into menu_items (cafe_id, category_id, name_kk, name_ru, name_en, description_kk, description_ru,
			description_en, image_url, image_key, price, original_price, is_available, is_popular, is_stop_list,
			preparation_time, sort_order, iiko_item_id)
		values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18)
		returning id, created_at, updated_at`,
		m.CafeID, m.CategoryID, m.NameKk, m.NameRu, m.NameEn, m.DescriptionKk, m.DescriptionRu, m.DescriptionEn,
		m.ImageURL, m.ImageKey, m.Price, m.OriginalPrice, m.Available, m.Popular, m.StopList, m.PreparationTime,
		m.SortOrder, m.IikoItemID,
	).Scan(&m.ID, &m.CreatedAt, &m.UpdatedAt)
}

func UpdateMenuItem(ctx context.Context, q db.DBTX, m *MenuItem) error {
	m.UpdatedAt = time.Now()
	_, err := q.Exec(ctx, `
		update menu_items set category_id = $2, name_kk = $3, name_ru = $4, name_en = $5, description_kk = $6,
			description_ru = $7, description_en = $8, image_url = $9, image_key = $10, price = $11,
			original_price = $12, is_available = $13, is_popular = $14, is_stop_list = $15, iiko_item_id = $16,
			updated_at = $17
		where id = $1`,
		m.ID, m.CategoryID, m.NameKk, m.NameRu, m.NameEn, m.DescriptionKk, m.DescriptionRu, m.DescriptionEn,
		m.ImageURL, m.ImageKey, m.Price, m.OriginalPrice, m.Available, m.Popular, m.StopList, m.IikoItemID, m.UpdatedAt)
	return err
}

func DeleteMenuItem(ctx context.Context, q db.DBTX, id uuid.UUID) error {
	_, err := q.Exec(ctx, `delete from menu_items where id = $1`, id)
	return err
}
