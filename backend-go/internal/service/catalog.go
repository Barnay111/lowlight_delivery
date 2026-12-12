package service

import (
	"context"
	"sort"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/cache"
	"lowlight/backend/internal/store"
)

// --- App catalog --------------------------------------------------------------------------------

// Catalog reads every app venue (rows with app_key) with sections, dishes and hours.
func (s *Service) Catalog(ctx context.Context) (*CatalogResponse, error) {
	q := s.pool
	out := &CatalogResponse{Categories: []CatalogCategory{}, Restaurants: []CatalogVenue{}}

	rows, err := q.Query(ctx, `
		SELECT catalog_key, name_kk, name_ru, name_en, icon_url, emoji
		FROM categories
		WHERE cafe_id IS NULL AND catalog_key IS NOT NULL AND is_active
		ORDER BY sort_order`)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var c CatalogCategory
		if err := rows.Scan(&c.ID, &c.NameKk, &c.NameRu, &c.NameEn, &c.ImageURL, &c.Emoji); err != nil {
			rows.Close()
			return nil, err
		}
		out.Categories = append(out.Categories, c)
	}
	rows.Close()

	sections := map[uuid.UUID][]CatalogSection{}
	rows, err = q.Query(ctx, `
		SELECT c.cafe_id, c.id, c.name_kk, c.name_ru, c.name_en
		FROM categories c JOIN restaurants r ON r.id = c.cafe_id
		WHERE r.app_key IS NOT NULL AND c.is_active
		ORDER BY c.cafe_id, c.sort_order`)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var cafeID, id uuid.UUID
		var sec CatalogSection
		if err := rows.Scan(&cafeID, &id, &sec.NameKk, &sec.NameRu, &sec.NameEn); err != nil {
			rows.Close()
			return nil, err
		}
		sec.ID = id.String()
		sections[cafeID] = append(sections[cafeID], sec)
	}
	rows.Close()

	items := map[uuid.UUID][]CatalogMenuItem{}
	rows, err = q.Query(ctx, `
		SELECT m.cafe_id, m.id, m.category_id, m.category_key, m.name_kk, m.name_ru, m.name_en,
		       m.description_kk, m.description_ru, m.description_en, m.image_url, m.price, m.original_price,
		       m.rating, COALESCE(m.reviews_count, 0), m.is_popular, m.preparation_time, m.weight, m.options_enabled
		FROM menu_items m JOIN restaurants r ON r.id = m.cafe_id
		WHERE r.app_key IS NOT NULL AND m.is_available AND NOT m.is_stop_list
		ORDER BY m.cafe_id, m.sort_order`)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var cafeID, id uuid.UUID
		var sectionID *uuid.UUID
		var m CatalogMenuItem
		if err := rows.Scan(&cafeID, &id, &sectionID, &m.CategoryKey, &m.NameKk, &m.NameRu, &m.NameEn,
			&m.DescriptionKk, &m.DescriptionRu, &m.DescriptionEn, &m.ImageURL, &m.Price, &m.OriginalPrice,
			&m.Rating, &m.ReviewsCount, &m.Popular, &m.PreparationTime, &m.Weight, &m.OptionsEnabled); err != nil {
			rows.Close()
			return nil, err
		}
		m.ID = id.String()
		m.SectionID = idString(sectionID)
		items[cafeID] = append(items[cafeID], m)
	}
	rows.Close()

	hours := map[uuid.UUID][]CatalogWorkingDay{}
	rows, err = q.Query(ctx, `
		SELECT w.cafe_id, w.day_of_week, to_char(w.open_time, 'HH24:MI'), to_char(w.close_time, 'HH24:MI'), w.is_day_off
		FROM working_hours w JOIN restaurants r ON r.id = w.cafe_id
		WHERE r.app_key IS NOT NULL
		ORDER BY w.cafe_id, w.day_of_week`)
	if err != nil {
		return nil, err
	}
	for rows.Next() {
		var cafeID uuid.UUID
		var d CatalogWorkingDay
		if err := rows.Scan(&cafeID, &d.DayOfWeek, &d.Open, &d.Close, &d.DayOff); err != nil {
			rows.Close()
			return nil, err
		}
		hours[cafeID] = append(hours[cafeID], d)
	}
	rows.Close()

	rows, err = q.Query(ctx, `
		SELECT r.id, r.app_key, COALESCE(r.name_ru, r.name_en, r.name_kk), r.rating, r.reviews_count, r.delivery_time_min,
		       r.delivery_time_max, r.cuisine_kk, r.cuisine_ru, r.cuisine_en, r.image_url, r.banner_url,
		       r.address, r.city, r.delivery_fee, r.free_delivery_threshold, r.is_open, r.app_tags, r.phone,
		       r.is_delivery_enabled, r.has_own_couriers, lp.accrual_percent, lp.max_redeem_percent, lp.inactivity_expiry_days
		FROM restaurants r
		LEFT JOIN loyalty_programs lp ON lp.restaurant_id = r.id AND lp.enabled
		WHERE r.app_key IS NOT NULL AND r.status = 'open'
		ORDER BY r.sort_order`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		var v CatalogVenue
		var accrual, maxRedeem *decimal.Decimal
		var expiryDays *int32
		var deliveryEnabled, ownCouriers bool
		if err := rows.Scan(&id, &v.ID, &v.Name, &v.Rating, &v.ReviewsCount, &v.DeliveryTimeMin, &v.DeliveryTimeMax,
			&v.CuisineKk, &v.CuisineRu, &v.CuisineEn, &v.ImageURL, &v.BannerURL, &v.Address, &v.City,
			&v.DeliveryFee, &v.FreeDeliveryThreshold, &v.Open, &v.Tags, &v.Phone,
			&deliveryEnabled, &ownCouriers, &accrual, &maxRedeem, &expiryDays); err != nil {
			return nil, err
		}
		v.UUID = id.String()
		v.DeliveryEnabled = deliveryAvailable(&store.Restaurant{DeliveryEnabled: deliveryEnabled, OwnCouriers: ownCouriers})
		v.DeliveryByVenue = venueCouriersOnly
		if freeDeliveryForAll {
			v.DeliveryFee, v.FreeDeliveryThreshold = &zero, &zero
		}
		v.Tags = emptyIfNil(v.Tags)
		v.Sections = emptyIfNil(sections[id])
		v.MenuItems = emptyIfNil(items[id])
		v.WorkingHours = emptyIfNil(hours[id])
		if accrual != nil {
			v.Loyalty = &CatalogLoyalty{AccrualPercent: *accrual, MaxRedeemPercent: *maxRedeem, InactivityExpiryDays: *expiryDays}
		}
		out.Restaurants = append(out.Restaurants, v)
	}
	return out, rows.Err()
}

// --- Restaurants --------------------------------------------------------------------------------

// withWorkingHours attaches each venue's hours with one batched query.
func (s *Service) withWorkingHours(ctx context.Context, restaurants []*store.Restaurant) ([]RestaurantResponse, error) {
	ids := make([]uuid.UUID, 0, len(restaurants))
	for _, r := range restaurants {
		ids = append(ids, r.ID)
	}
	hours, err := store.ListWorkingHoursFor(ctx, s.pool, ids)
	if err != nil {
		return nil, err
	}
	out := make([]RestaurantResponse, 0, len(restaurants))
	for _, r := range restaurants {
		out = append(out, toRestaurant(r, toWorkingHoursList(hours[r.ID])))
	}
	return out, nil
}

// TopRestaurants lists open venues by rating (cached).
func (s *Service) TopRestaurants(ctx context.Context) ([]RestaurantResponse, error) {
	return cache.Get(ctx, s.cache, "restaurants:top", func() ([]RestaurantResponse, error) {
		rs, err := store.ListOpenRestaurantsByRating(ctx, s.pool)
		if err != nil {
			return nil, err
		}
		return s.withWorkingHours(ctx, rs)
	})
}

// SearchRestaurants filters by name/city/cuisine tag; sort "rating_asc" reverses the order.
func (s *Service) SearchRestaurants(ctx context.Context, query, city, tag, sortBy string) ([]RestaurantResponse, error) {
	rs, err := store.SearchRestaurants(ctx, s.pool, strings.TrimSpace(query), strings.TrimSpace(city), strings.TrimSpace(tag))
	if err != nil {
		return nil, err
	}
	out, err := s.withWorkingHours(ctx, rs)
	if err != nil {
		return nil, err
	}
	if sortBy == "rating_asc" {
		rating := func(r RestaurantResponse) decimal.Decimal {
			if r.Rating == nil {
				return decimal.Zero
			}
			return *r.Rating
		}
		sort.SliceStable(out, func(i, j int) bool { return rating(out[i]).LessThan(rating(out[j])) })
	}
	return out, nil
}

func (s *Service) RestaurantDetail(ctx context.Context, id uuid.UUID) (*RestaurantDetailResponse, error) {
	return cache.Get(ctx, s.cache, "restaurants:detail:"+id.String(), func() (*RestaurantDetailResponse, error) {
		r, err := store.GetRestaurant(ctx, s.pool, id)
		if err != nil {
			return nil, orNotFound(err, "Restaurant not found: %s", id)
		}
		siblings := []RestaurantResponse{}
		if r.OwnerID != nil {
			rs, err := store.ListSiblingBranches(ctx, s.pool, *r.OwnerID, id)
			if err != nil {
				return nil, err
			}
			for _, b := range rs {
				siblings = append(siblings, toRestaurant(b, nil))
			}
		}
		categories, err := store.ListActiveCategories(ctx, s.pool, id)
		if err != nil {
			return nil, err
		}
		items, err := store.ListMenuItemsByCafe(ctx, s.pool, id)
		if err != nil {
			return nil, err
		}
		hours, err := store.ListWorkingHours(ctx, s.pool, id)
		if err != nil {
			return nil, err
		}
		return &RestaurantDetailResponse{
			Restaurant:      toRestaurant(r, nil),
			Categories:      toCategories(categories),
			MenuItems:       s.toMenuItems(items),
			WorkingHours:    toWorkingHoursList(hours),
			SiblingBranches: siblings,
		}, nil
	})
}

func (s *Service) GlobalCategories(ctx context.Context) ([]CategoryResponse, error) {
	return cache.Get(ctx, s.cache, "categories:global", func() ([]CategoryResponse, error) {
		cs, err := store.ListGlobalCategories(ctx, s.pool)
		if err != nil {
			return nil, err
		}
		return toCategories(cs), nil
	})
}

func (s *Service) PopularItems(ctx context.Context) ([]MenuItemResponse, error) {
	return cache.Get(ctx, s.cache, "menu-items:popular", func() ([]MenuItemResponse, error) {
		items, err := store.ListPopularMenuItems(ctx, s.pool, 10)
		if err != nil {
			return nil, err
		}
		return s.toMenuItems(items), nil
	})
}

// --- Favorites ----------------------------------------------------------------------------------

func (s *Service) Favorites(ctx context.Context, userID uuid.UUID) ([]RestaurantResponse, error) {
	ids, err := store.ListFavoriteCafeIDs(ctx, s.pool, userID)
	if err != nil || len(ids) == 0 {
		return []RestaurantResponse{}, err
	}
	rs, err := store.ListRestaurantsByIDs(ctx, s.pool, ids)
	if err != nil {
		return nil, err
	}
	return s.withWorkingHours(ctx, rs)
}

func (s *Service) ToggleFavorite(ctx context.Context, userID, cafeID uuid.UUID) (bool, error) {
	if _, err := store.GetRestaurant(ctx, s.pool, cafeID); err != nil {
		return false, orNotFound(err, "Restaurant not found: %s", cafeID)
	}
	return store.ToggleFavorite(ctx, s.pool, userID, cafeID)
}

// --- Onboarding ---------------------------------------------------------------------------------

type OnboardRestaurantRequest struct {
	NameRu        string  `json:"nameRu"`
	NameKk        *string `json:"nameKk"`
	Address       string  `json:"address"`
	Phone         string  `json:"phone"`
	City          *string `json:"city"`
	RequisitesURL *string `json:"requisitesUrl"`
}

// SubmitRestaurant is self-serve onboarding: the venue starts pending moderation and
// closed, invisible to customers, until an admin approves it.
func (s *Service) SubmitRestaurant(ctx context.Context, ownerID uuid.UUID, req OnboardRestaurantRequest) (*RestaurantResponse, error) {
	if _, err := store.GetRestaurantByOwner(ctx, s.pool, ownerID); err == nil {
		return nil, apperr.Conflict("You already have a restaurant registered")
	}
	city := "Алматы"
	if req.City != nil {
		city = *req.City
	}
	r := &store.Restaurant{OwnerID: &ownerID, NameRu: &req.NameRu, NameKk: req.NameKk, Address: &req.Address,
		Phone: &req.Phone, City: &city, RequisitesURL: req.RequisitesURL, ModerationStatus: "pending_approval",
		Status: "closed", Open: false}
	if err := store.InsertRestaurant(ctx, s.pool, r); err != nil {
		return nil, err
	}
	resp := toRestaurant(r, nil)
	return &resp, nil
}

// DecideModeration approves or rejects a venue (admins only). Approval does not open it.
func (s *Service) DecideModeration(ctx context.Context, role string, id uuid.UUID, decision string) (*RestaurantResponse, error) {
	if role != "admin" {
		return nil, apperr.Forbidden("Admin role required")
	}
	r, err := store.GetRestaurant(ctx, s.pool, id)
	if err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", id)
	}
	if err := store.SetRestaurantModeration(ctx, s.pool, id, decision); err != nil {
		return nil, err
	}
	r.ModerationStatus = decision
	resp := toRestaurant(r, nil)
	return &resp, nil
}

// --- Staff: venue, menu, categories, hours ------------------------------------------------------

func (s *Service) MyRestaurant(ctx context.Context, ownerID uuid.UUID) (*RestaurantResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	resp := toRestaurant(r, nil)
	return &resp, nil
}

// SetOpen is the open/closed shift toggle, allowed only once moderation approved the venue.
func (s *Service) SetOpen(ctx context.Context, ownerID uuid.UUID, open bool) (*RestaurantResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	if r.ModerationStatus != "approved" {
		return nil, apperr.Conflict("Restaurant is not approved yet")
	}
	r.Open = open
	r.Status = "closed"
	if open {
		r.Status = "open"
	}
	if err := store.SetRestaurantOpen(ctx, s.pool, r.ID, r.Open, r.Status); err != nil {
		return nil, err
	}
	resp := toRestaurant(r, nil)
	return &resp, nil
}

// SetOwnCouriers: the venue says it delivers with its own couriers (or stops doing so).
func (s *Service) SetOwnCouriers(ctx context.Context, ownerID uuid.UUID, own bool) (*RestaurantResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	if err := store.SetRestaurantOwnCouriers(ctx, s.pool, r.ID, own); err != nil {
		return nil, err
	}
	r.OwnCouriers = own
	s.cache.Evict(ctx, "restaurants:top", "restaurants:detail:"+r.ID.String())
	resp := toRestaurant(r, nil)
	return &resp, nil
}

func (s *Service) StaffMenuItems(ctx context.Context, ownerID uuid.UUID) ([]MenuItemResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	items, err := store.ListMenuItemsByCafe(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	return s.toMenuItems(items), nil
}

type MenuItemUpsertRequest struct {
	CategoryID    *string          `json:"categoryId"`
	NameKk        *string          `json:"nameKk"`
	NameRu        *string          `json:"nameRu"`
	NameEn        *string          `json:"nameEn"`
	DescriptionKk *string          `json:"descriptionKk"`
	DescriptionRu *string          `json:"descriptionRu"`
	DescriptionEn *string          `json:"descriptionEn"`
	ImageURL      *string          `json:"imageUrl"`
	ImageKey      *string          `json:"imageKey"`
	Price         *decimal.Decimal `json:"price"`
	OriginalPrice *decimal.Decimal `json:"originalPrice"`
	Available     *bool            `json:"available"`
	Popular       *bool            `json:"popular"`
	StopList      *bool            `json:"stopList"`
}

func applyMenuItem(m *store.MenuItem, req MenuItemUpsertRequest) error {
	if req.CategoryID != nil && strings.TrimSpace(*req.CategoryID) != "" {
		id, err := uuid.Parse(strings.TrimSpace(*req.CategoryID))
		if err != nil {
			return apperr.BadRequest("Invalid categoryId: %s", *req.CategoryID)
		}
		m.CategoryID = &id
	}
	m.NameKk, m.NameRu, m.NameEn = req.NameKk, req.NameRu, req.NameEn
	m.DescriptionKk, m.DescriptionRu, m.DescriptionEn = req.DescriptionKk, req.DescriptionRu, req.DescriptionEn
	m.ImageURL, m.ImageKey = req.ImageURL, req.ImageKey
	m.Price = *req.Price
	m.OriginalPrice = req.OriginalPrice
	if req.Available != nil {
		m.Available = *req.Available
	}
	if req.Popular != nil {
		m.Popular = *req.Popular
	}
	if req.StopList != nil {
		m.StopList = *req.StopList
	}
	return nil
}

func (s *Service) CreateMenuItem(ctx context.Context, ownerID uuid.UUID, req MenuItemUpsertRequest) (*MenuItemResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	m := &store.MenuItem{CafeID: r.ID, Available: true}
	if err := applyMenuItem(m, req); err != nil {
		return nil, err
	}
	if err := store.InsertMenuItem(ctx, s.pool, m); err != nil {
		return nil, err
	}
	resp := s.toMenuItem(m)
	return &resp, nil
}

// ownedMenuItem loads a dish and checks it belongs to the caller's venue.
func (s *Service) ownedMenuItem(ctx context.Context, ownerID, itemID uuid.UUID) (*store.MenuItem, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	m, err := store.GetMenuItem(ctx, s.pool, itemID)
	if err != nil {
		return nil, orNotFound(err, "Menu item not found: %s", itemID)
	}
	if m.CafeID != r.ID {
		return nil, apperr.Forbidden("This menu item does not belong to your restaurant")
	}
	return m, nil
}

func (s *Service) UpdateMenuItem(ctx context.Context, ownerID, itemID uuid.UUID, req MenuItemUpsertRequest) (*MenuItemResponse, error) {
	m, err := s.ownedMenuItem(ctx, ownerID, itemID)
	if err != nil {
		return nil, err
	}
	if err := applyMenuItem(m, req); err != nil {
		return nil, err
	}
	if err := store.UpdateMenuItem(ctx, s.pool, m); err != nil {
		return nil, err
	}
	resp := s.toMenuItem(m)
	return &resp, nil
}

func (s *Service) DeleteMenuItem(ctx context.Context, ownerID, itemID uuid.UUID) error {
	m, err := s.ownedMenuItem(ctx, ownerID, itemID)
	if err != nil {
		return err
	}
	return store.DeleteMenuItem(ctx, s.pool, m.ID)
}

func (s *Service) StaffCategories(ctx context.Context, ownerID uuid.UUID) ([]CategoryResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	cs, err := store.ListActiveCategories(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	return toCategories(cs), nil
}

type CategoryUpsertRequest struct {
	NameKk    *string `json:"nameKk"`
	NameRu    *string `json:"nameRu"`
	NameEn    *string `json:"nameEn"`
	IconURL   *string `json:"iconUrl"`
	SortOrder *int32  `json:"sortOrder"`
}

func applyCategory(c *store.Category, req CategoryUpsertRequest) {
	c.NameKk, c.NameRu, c.NameEn, c.IconURL = req.NameKk, req.NameRu, req.NameEn, req.IconURL
	if req.SortOrder != nil {
		c.SortOrder = req.SortOrder
	}
	c.Active = true
}

func (s *Service) CreateCategory(ctx context.Context, ownerID uuid.UUID, req CategoryUpsertRequest) (*CategoryResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	c := &store.Category{CafeID: &r.ID}
	applyCategory(c, req)
	if err := store.InsertCategory(ctx, s.pool, c); err != nil {
		return nil, err
	}
	resp := toCategory(c)
	return &resp, nil
}

func (s *Service) ownedCategory(ctx context.Context, ownerID, categoryID uuid.UUID) (*store.Category, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	c, err := store.GetCategory(ctx, s.pool, categoryID)
	if err != nil {
		return nil, orNotFound(err, "Category not found: %s", categoryID)
	}
	if c.CafeID == nil || *c.CafeID != r.ID {
		return nil, apperr.Forbidden("This category does not belong to your restaurant")
	}
	return c, nil
}

func (s *Service) UpdateCategory(ctx context.Context, ownerID, categoryID uuid.UUID, req CategoryUpsertRequest) (*CategoryResponse, error) {
	c, err := s.ownedCategory(ctx, ownerID, categoryID)
	if err != nil {
		return nil, err
	}
	applyCategory(c, req)
	if err := store.UpdateCategory(ctx, s.pool, c); err != nil {
		return nil, err
	}
	resp := toCategory(c)
	return &resp, nil
}

func (s *Service) DeleteCategory(ctx context.Context, ownerID, categoryID uuid.UUID) error {
	c, err := s.ownedCategory(ctx, ownerID, categoryID)
	if err != nil {
		return err
	}
	return store.DeleteCategory(ctx, s.pool, c.ID)
}

func (s *Service) StaffWorkingHours(ctx context.Context, ownerID uuid.UUID) ([]WorkingHoursResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	hours, err := store.ListWorkingHours(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	return toWorkingHoursList(hours), nil
}

type WorkingHoursEntry struct {
	DayOfWeek int   `json:"dayOfWeek"`
	OpenTime  Clock `json:"openTime"`
	CloseTime Clock `json:"closeTime"`
	DayOff    bool  `json:"dayOff"`
}

func (s *Service) SetWorkingHours(ctx context.Context, ownerID uuid.UUID, entries []WorkingHoursEntry) ([]WorkingHoursResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	for _, e := range entries {
		if e.DayOfWeek < 0 || e.DayOfWeek > 6 {
			return nil, apperr.Validation([]string{"dayOfWeek: must be between 0 and 6"})
		}
	}
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		for _, e := range entries {
			h := store.WorkingHours{CafeID: r.ID, DayOfWeek: int32(e.DayOfWeek), DayOff: e.DayOff,
				OpenTime: e.OpenTime.Time, CloseTime: e.CloseTime.Time}
			if err := store.UpsertWorkingHours(ctx, tx, h); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.StaffWorkingHours(ctx, ownerID)
}
