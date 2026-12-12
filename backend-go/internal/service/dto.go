package service

import (
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/integrations/storage"
	"lowlight/backend/internal/store"
)

// JSON response shapes. Field names and nulls match what the mobile apps were built against.

// --- Date/time helpers ----------------------------------------------------------------------

// Date is a calendar day, serialized as "2006-01-02".
type Date struct{ time.Time }

func (d Date) MarshalJSON() ([]byte, error) { return []byte(`"` + d.Format("2006-01-02") + `"`), nil }

func (d *Date) UnmarshalJSON(b []byte) error {
	s := strings.Trim(string(b), `"`)
	if s == "null" || s == "" {
		return nil
	}
	t, err := time.Parse("2006-01-02", s)
	if err != nil {
		return fmt.Errorf("date must be YYYY-MM-DD")
	}
	d.Time = t
	return nil
}

// Clock is a time of day, serialized as "15:04:05" and accepted as "15:04" or "15:04:05".
type Clock struct {
	pgtype.Time
}

func (c Clock) MarshalJSON() ([]byte, error) {
	if !c.Valid {
		return []byte("null"), nil
	}
	return []byte(`"` + clockString(c.Time, true) + `"`), nil
}

func (c *Clock) UnmarshalJSON(b []byte) error {
	s := strings.Trim(string(b), `"`)
	if s == "null" || s == "" {
		c.Valid = false
		return nil
	}
	for _, layout := range []string{"15:04:05", "15:04", "15:04:05.999999999"} {
		if t, err := time.Parse(layout, s); err == nil {
			c.Time = pgtype.Time{
				Microseconds: int64(t.Hour())*3_600_000_000 + int64(t.Minute())*60_000_000 +
					int64(t.Second())*1_000_000 + int64(t.Nanosecond()/1000),
				Valid: true,
			}
			return nil
		}
	}
	return fmt.Errorf("time must be HH:mm or HH:mm:ss")
}

// clockString formats a time of day as HH:mm:ss (withSeconds) or HH:mm.
func clockString(t pgtype.Time, withSeconds bool) string {
	total := t.Microseconds / 1_000_000
	h, m, s := total/3600, (total%3600)/60, total%60
	if withSeconds {
		return fmt.Sprintf("%02d:%02d:%02d", h, m, s)
	}
	return fmt.Sprintf("%02d:%02d", h, m)
}

// hhmm is the "HH:mm" string used for working hours, nil when unset.
func hhmm(t pgtype.Time) *string {
	if !t.Valid {
		return nil
	}
	s := clockString(t, false)
	return &s
}

func utc(t time.Time) time.Time { return t.UTC() }

func utcPtr(t *time.Time) *time.Time {
	if t == nil {
		return nil
	}
	u := t.UTC()
	return &u
}

func idString(id *uuid.UUID) *string {
	if id == nil {
		return nil
	}
	s := id.String()
	return &s
}

func emptyIfNil[T any](s []T) []T {
	if s == nil {
		return []T{}
	}
	return s
}

// --- Auth -----------------------------------------------------------------------------------

type AuthResponse struct {
	AccessToken      string      `json:"accessToken"`
	RefreshToken     string      `json:"refreshToken"`
	ExpiresInSeconds int64       `json:"expiresInSeconds"`
	User             UserSummary `json:"user"`
}

type UserSummary struct {
	ID        string  `json:"id"`
	Email     *string `json:"email"`
	FullName  *string `json:"fullName"`
	Role      string  `json:"role"`
	Anonymous bool    `json:"anonymous"`
}

type ProfileResponse struct {
	ID                 string  `json:"id"`
	Email              *string `json:"email"`
	FullName           *string `json:"fullName"`
	Phone              *string `json:"phone"`
	Anonymous          bool    `json:"anonymous"`
	NotifyOrderUpdates bool    `json:"notifyOrderUpdates"`
	NotifyPromotions   bool    `json:"notifyPromotions"`
}

// --- Restaurants & menu ----------------------------------------------------------------------

type WorkingHoursResponse struct {
	DayOfWeek int32   `json:"dayOfWeek"`
	OpenTime  *string `json:"openTime"`
	CloseTime *string `json:"closeTime"`
	DayOff    bool    `json:"dayOff"`
}

func toWorkingHours(h store.WorkingHours) WorkingHoursResponse {
	return WorkingHoursResponse{DayOfWeek: h.DayOfWeek, OpenTime: hhmm(h.OpenTime), CloseTime: hhmm(h.CloseTime), DayOff: h.DayOff}
}

func toWorkingHoursList(hours []store.WorkingHours) []WorkingHoursResponse {
	out := make([]WorkingHoursResponse, 0, len(hours))
	for _, h := range hours {
		out = append(out, toWorkingHours(h))
	}
	return out
}

type RestaurantResponse struct {
	ID                  string                 `json:"id"`
	OwnerID             *string                `json:"ownerId"`
	NameKk              *string                `json:"nameKk"`
	NameRu              *string                `json:"nameRu"`
	NameEn              *string                `json:"nameEn"`
	DescriptionKk       *string                `json:"descriptionKk"`
	DescriptionRu       *string                `json:"descriptionRu"`
	DescriptionEn       *string                `json:"descriptionEn"`
	ImageURL            *string                `json:"imageUrl"`
	BannerURL           *string                `json:"bannerUrl"`
	Address             *string                `json:"address"`
	Phone               *string                `json:"phone"`
	City                *string                `json:"city"`
	Rating              *decimal.Decimal       `json:"rating"`
	Latitude            *decimal.Decimal       `json:"latitude"`
	Longitude           *decimal.Decimal       `json:"longitude"`
	DeliveryTimeMin     *int32                 `json:"deliveryTimeMin"`
	DeliveryTimeMax     *int32                 `json:"deliveryTimeMax"`
	DeliveryFee         *decimal.Decimal       `json:"deliveryFee"`
	MinimumOrder        *decimal.Decimal       `json:"minimumOrder"`
	Open                bool                   `json:"open"`
	Status              string                 `json:"status"`
	Slug                *string                `json:"slug"`
	KaspiLink           *string                `json:"kaspiLink"`
	DeliveryEnabled     bool                   `json:"deliveryEnabled"` // delivery can be ordered right now
	OwnCouriers         bool                   `json:"ownCouriers"`     // the venue has its own couriers
	DeliveryByVenue     bool                   `json:"deliveryByVenue"` // orders are carried by the venue's couriers
	PickupEnabled       bool                   `json:"pickupEnabled"`
	BookingEnabled      bool                   `json:"bookingEnabled"`
	CertificatesEnabled bool                   `json:"certificatesEnabled"`
	ModerationStatus    string                 `json:"moderationStatus"`
	CuisineTags         []string               `json:"cuisineTags"`
	WorkingHours        []WorkingHoursResponse `json:"workingHours"`
}

// freeDeliveryForAll mirrors config Delivery.FreeForAll (set once in New): venue cards then
// show a zero delivery fee, which is what the apps fall back to when the quote is unreachable.
var freeDeliveryForAll bool

// venueCouriersOnly mirrors config Delivery.VenueCouriersOnly (set once in New).
var venueCouriersOnly bool

// deliveryAvailable: while the platform has no couriers, only venues with their own deliver.
func deliveryAvailable(r *store.Restaurant) bool {
	return r.DeliveryEnabled && (!venueCouriersOnly || r.OwnCouriers)
}

var zero = decimal.Zero

func venueDeliveryFee(fee *decimal.Decimal) *decimal.Decimal {
	if freeDeliveryForAll {
		return &zero // also when unset: the iOS app would otherwise fall back to 600 ₸
	}
	return fee
}

func toRestaurant(r *store.Restaurant, hours []WorkingHoursResponse) RestaurantResponse {
	return RestaurantResponse{
		ID: r.ID.String(), OwnerID: idString(r.OwnerID),
		NameKk: r.NameKk, NameRu: r.NameRu, NameEn: r.NameEn,
		DescriptionKk: r.DescriptionKk, DescriptionRu: r.DescriptionRu, DescriptionEn: r.DescriptionEn,
		ImageURL: r.ImageURL, BannerURL: r.BannerURL, Address: r.Address, Phone: r.Phone, City: r.City,
		Rating: r.Rating, Latitude: r.Latitude, Longitude: r.Longitude,
		DeliveryTimeMin: r.DeliveryTimeMin, DeliveryTimeMax: r.DeliveryTimeMax,
		DeliveryFee: venueDeliveryFee(r.DeliveryFee), MinimumOrder: r.MinimumOrder,
		Open: r.Open, Status: r.Status, Slug: r.Slug, KaspiLink: r.KaspiLink,
		DeliveryEnabled: deliveryAvailable(r), OwnCouriers: r.OwnCouriers, DeliveryByVenue: venueCouriersOnly,
		PickupEnabled: r.PickupEnabled, BookingEnabled: r.BookingEnabled,
		CertificatesEnabled: r.CertificatesEnabled, ModerationStatus: r.ModerationStatus,
		CuisineTags: emptyIfNil(r.CuisineTags), WorkingHours: emptyIfNil(hours),
	}
}

type CategoryResponse struct {
	ID          string  `json:"id"`
	CafeID      *string `json:"cafeId"`
	NameKk      *string `json:"nameKk"`
	NameRu      *string `json:"nameRu"`
	NameEn      *string `json:"nameEn"`
	IconURL     *string `json:"iconUrl"`
	SortOrder   *int32  `json:"sortOrder"`
	HomeVisible bool    `json:"homeVisible"`
}

func toCategory(c *store.Category) CategoryResponse {
	return CategoryResponse{ID: c.ID.String(), CafeID: idString(c.CafeID), NameKk: c.NameKk, NameRu: c.NameRu,
		NameEn: c.NameEn, IconURL: c.IconURL, SortOrder: c.SortOrder, HomeVisible: c.HomeVisible}
}

func toCategories(cs []*store.Category) []CategoryResponse {
	out := make([]CategoryResponse, 0, len(cs))
	for _, c := range cs {
		out = append(out, toCategory(c))
	}
	return out
}

type MenuItemResponse struct {
	ID               string                 `json:"id"`
	CafeID           string                 `json:"cafeId"`
	CategoryID       *string                `json:"categoryId"`
	NameKk           *string                `json:"nameKk"`
	NameRu           *string                `json:"nameRu"`
	NameEn           *string                `json:"nameEn"`
	DescriptionKk    *string                `json:"descriptionKk"`
	DescriptionRu    *string                `json:"descriptionRu"`
	DescriptionEn    *string                `json:"descriptionEn"`
	ImageURL         *string                `json:"imageUrl"`
	ImageKey         *string                `json:"imageKey"`
	Image            *storage.ImageVariants `json:"image"` // three R2 renditions; prefer over imageUrl
	Price            decimal.Decimal        `json:"price"`
	OriginalPrice    *decimal.Decimal       `json:"originalPrice"`
	Available        bool                   `json:"available"`
	Popular          bool                   `json:"popular"`
	StopList         bool                   `json:"stopList"`
	PreparationTime  *int32                 `json:"preparationTime"`
	RatingPercentage *int32                 `json:"ratingPercentage"`
	ReviewsCount     *int32                 `json:"reviewsCount"`
	TagBadge         *string                `json:"tagBadge"`
	Orderable        bool                   `json:"orderable"`
}

func (s *Service) toMenuItem(m *store.MenuItem) MenuItemResponse {
	return MenuItemResponse{
		ID: m.ID.String(), CafeID: m.CafeID.String(), CategoryID: idString(m.CategoryID),
		NameKk: m.NameKk, NameRu: m.NameRu, NameEn: m.NameEn,
		DescriptionKk: m.DescriptionKk, DescriptionRu: m.DescriptionRu, DescriptionEn: m.DescriptionEn,
		ImageURL: m.ImageURL, ImageKey: m.ImageKey, Image: s.storage.Variants(m.ImageKey),
		Price: m.Price, OriginalPrice: m.OriginalPrice, Available: m.Available, Popular: m.Popular,
		StopList: m.StopList, PreparationTime: m.PreparationTime, RatingPercentage: m.RatingPercentage,
		ReviewsCount: m.ReviewsCount, TagBadge: m.TagBadge, Orderable: m.Orderable(),
	}
}

func (s *Service) toMenuItems(ms []*store.MenuItem) []MenuItemResponse {
	out := make([]MenuItemResponse, 0, len(ms))
	for _, m := range ms {
		out = append(out, s.toMenuItem(m))
	}
	return out
}

type RestaurantDetailResponse struct {
	Restaurant      RestaurantResponse     `json:"restaurant"`
	Categories      []CategoryResponse     `json:"categories"`
	MenuItems       []MenuItemResponse     `json:"menuItems"`
	WorkingHours    []WorkingHoursResponse `json:"workingHours"`
	SiblingBranches []RestaurantResponse   `json:"siblingBranches"`
}

// --- Orders -----------------------------------------------------------------------------------

type OrderResponse struct {
	ID                 string              `json:"id"`
	CafeID             string              `json:"cafeId"`
	OrderType          string              `json:"orderType"`
	Status             string              `json:"status"`
	PaymentMethod      string              `json:"paymentMethod"`
	PaymentStatus      string              `json:"paymentStatus"`
	PaymentURL         *string             `json:"paymentUrl"`
	CustomerName       string              `json:"customerName"`
	CustomerPhone      string              `json:"customerPhone"`
	DeliveryAddress    *string             `json:"deliveryAddress"`
	Notes              *string             `json:"notes"`
	ItemsTotal         decimal.Decimal     `json:"itemsTotal"`
	DeliveryFee        decimal.Decimal     `json:"deliveryFee"`
	SmallOrderFee      decimal.Decimal     `json:"smallOrderFee"`
	SurgeMultiplier    decimal.Decimal     `json:"surgeMultiplier"`
	DeliveryDistanceKm *decimal.Decimal    `json:"deliveryDistanceKm"`
	TotalAmount        decimal.Decimal     `json:"totalAmount"`
	Items              []OrderItemResponse `json:"items"`
	CreatedAt          time.Time           `json:"createdAt"`
	BonusSpent         decimal.Decimal     `json:"bonusSpent"`
	BonusEarned        decimal.Decimal     `json:"bonusEarned"`
	CourierName        *string             `json:"courierName"` // courier on the way; null until one takes the order
	CourierPhone       *string             `json:"courierPhone"`
	DeliveryByVenue    bool                `json:"deliveryByVenue"` // delivery carried by the venue's own courier
	TableID            *string             `json:"tableId"`         // dine_in: the table to serve
	TableNumber        *string             `json:"tableNumber"`     // dine_in: shown to the waiter
}

type OrderItemResponse struct {
	MenuItemID *string         `json:"menuItemId"`
	Name       string          `json:"name"`
	Price      decimal.Decimal `json:"price"`
	Quantity   int32           `json:"quantity"`
}

type AnalyticsResponse struct {
	Date         Date            `json:"date"`
	OrderCount   int             `json:"orderCount"`
	Revenue      decimal.Decimal `json:"revenue"`
	AverageCheck decimal.Decimal `json:"averageCheck"`
}

// --- Courier ----------------------------------------------------------------------------------

type CourierMeResponse struct {
	ID                string          `json:"id"`
	FullName          *string         `json:"fullName"`
	Phone             *string         `json:"phone"`
	Email             *string         `json:"email"`
	OnShift           bool            `json:"onShift"`
	CommissionPercent int             `json:"commissionPercent"`
	TodayDeliveries   int             `json:"todayDeliveries"`
	TodayEarnings     decimal.Decimal `json:"todayEarnings"`
}

type CourierOrderResponse struct {
	ID              string             `json:"id"`
	Status          string             `json:"status"`
	Venue           *CourierVenue      `json:"venue"`
	CustomerName    string             `json:"customerName"`
	CustomerPhone   string             `json:"customerPhone"`
	DeliveryAddress *string            `json:"deliveryAddress"`
	Notes           *string            `json:"notes"`
	Items           []CourierOrderItem `json:"items"`
	TotalAmount     decimal.Decimal    `json:"totalAmount"`
	PaymentMethod   string             `json:"paymentMethod"`
	CashToCollect   decimal.Decimal    `json:"cashToCollect"` // total for cash orders, 0 when paid online
	DeliveryFee     decimal.Decimal    `json:"deliveryFee"`
	Commission      decimal.Decimal    `json:"commission"`
	Payout          decimal.Decimal    `json:"payout"`
	CreatedAt       time.Time          `json:"createdAt"`
	AssignedAt      *time.Time         `json:"assignedAt"`
	PickedUpAt      *time.Time         `json:"pickedUpAt"`
	DeliveredAt     *time.Time         `json:"deliveredAt"`
}

type CourierVenue struct {
	ID        string           `json:"id"`
	Name      *string          `json:"name"`
	Address   *string          `json:"address"`
	Phone     *string          `json:"phone"`
	Latitude  *decimal.Decimal `json:"latitude"`
	Longitude *decimal.Decimal `json:"longitude"`
}

type CourierOrderItem struct {
	Name     string `json:"name"`
	Quantity int32  `json:"quantity"`
}

type CourierEarningsResponse struct {
	Period       string                 `json:"period"`
	Deliveries   int                    `json:"deliveries"`
	DeliveryFees decimal.Decimal        `json:"deliveryFees"`
	Commission   decimal.Decimal        `json:"commission"`
	Payout       decimal.Decimal        `json:"payout"`
	Orders       []CourierOrderResponse `json:"orders"`
}

// --- Loyalty ----------------------------------------------------------------------------------

type LoyaltyBalanceResponse struct {
	RestaurantID     string           `json:"restaurantId"`
	VenueKey         *string          `json:"venueKey"`
	RestaurantName   *string          `json:"restaurantName"`
	Balance          decimal.Decimal  `json:"balance"`
	ExpiresAt        *time.Time       `json:"expiresAt"`
	Accruing         bool             `json:"accruing"`
	AccrualPercent   *decimal.Decimal `json:"accrualPercent"`
	MaxRedeemPercent *decimal.Decimal `json:"maxRedeemPercent"`
}

type LoyaltyProgramResponse struct {
	Enabled              bool            `json:"enabled"`
	AccrualPercent       decimal.Decimal `json:"accrualPercent"`
	MaxRedeemPercent     decimal.Decimal `json:"maxRedeemPercent"`
	InactivityExpiryDays int32           `json:"inactivityExpiryDays"`
	RulesUpdatedAt       time.Time       `json:"rulesUpdatedAt"`
}

// --- Reservations & group orders ----------------------------------------------------------------

type RestaurantTableResponse struct {
	ID          string `json:"id"`
	TableNumber string `json:"tableNumber"`
	Capacity    int32  `json:"capacity"`
}

type ReservationResponse struct {
	ID              string  `json:"id"`
	CafeID          string  `json:"cafeId"`
	TableID         string  `json:"tableId"`
	TableNumber     string  `json:"tableNumber"`
	Status          string  `json:"status"`
	CustomerName    string  `json:"customerName"`
	CustomerPhone   string  `json:"customerPhone"`
	Date            Date    `json:"date"`
	Time            Clock   `json:"time"`
	DurationMinutes int32   `json:"durationMinutes"`
	GuestsCount     int32   `json:"guestsCount"`
	Notes           *string `json:"notes"`
}

type GroupOrderResponse struct {
	ID         string           `json:"id"`
	CafeID     string           `json:"cafeId"`
	HostUserID string           `json:"hostUserId"`
	Status     string           `json:"status"`
	Items      []GroupOrderItem `json:"items"`
	Total      decimal.Decimal  `json:"total"`
}

type GroupOrderItem struct {
	ID           string          `json:"id"`
	UserID       string          `json:"userId"`
	UserName     string          `json:"userName"`
	MenuItemID   string          `json:"menuItemId"`
	MenuItemName string          `json:"menuItemName"`
	Price        decimal.Decimal `json:"price"`
	Quantity     int32           `json:"quantity"`
}

// --- Catalog ----------------------------------------------------------------------------------

// CatalogResponse is everything the apps show in their catalog, in one payload. Image fields
// are paths served by this backend ("/catalog/logo_kfc.png").
type CatalogResponse struct {
	Categories  []CatalogCategory `json:"categories"`
	Restaurants []CatalogVenue    `json:"restaurants"`
}

type CatalogCategory struct {
	ID       *string `json:"id"`
	NameKk   *string `json:"nameKk"`
	NameRu   *string `json:"nameRu"`
	NameEn   *string `json:"nameEn"`
	ImageURL *string `json:"imageUrl"`
	Emoji    *string `json:"emoji"`
}

type CatalogVenue struct {
	ID                    *string             `json:"id"`   // stable app key, e.g. "rest_bk"
	UUID                  string              `json:"uuid"` // database id
	Name                  *string             `json:"name"`
	Rating                *decimal.Decimal    `json:"rating"`
	ReviewsCount          int32               `json:"reviewsCount"`
	DeliveryTimeMin       *int32              `json:"deliveryTimeMin"`
	DeliveryTimeMax       *int32              `json:"deliveryTimeMax"`
	CuisineKk             *string             `json:"cuisineKk"`
	CuisineRu             *string             `json:"cuisineRu"`
	CuisineEn             *string             `json:"cuisineEn"`
	ImageURL              *string             `json:"imageUrl"`
	BannerURL             *string             `json:"bannerUrl"`
	Address               *string             `json:"address"`
	City                  *string             `json:"city"`
	Phone                 *string             `json:"phone"`
	DeliveryFee           *decimal.Decimal    `json:"deliveryFee"`
	FreeDeliveryThreshold *decimal.Decimal    `json:"freeDeliveryThreshold"`
	DeliveryEnabled       bool                `json:"deliveryEnabled"` // false: pickup only
	DeliveryByVenue       bool                `json:"deliveryByVenue"` // carried by the venue's own couriers
	Open                  bool                `json:"open"`
	Tags                  []string            `json:"tags"`
	Sections              []CatalogSection    `json:"sections"`
	MenuItems             []CatalogMenuItem   `json:"menuItems"`
	WorkingHours          []CatalogWorkingDay `json:"workingHours"` // empty when the venue has not entered its hours
	Loyalty               *CatalogLoyalty     `json:"loyalty"`      // null when the venue has no active bonus program
}

type CatalogLoyalty struct {
	AccrualPercent       decimal.Decimal `json:"accrualPercent"`
	MaxRedeemPercent     decimal.Decimal `json:"maxRedeemPercent"`
	InactivityExpiryDays int32           `json:"inactivityExpiryDays"`
}

type CatalogWorkingDay struct {
	DayOfWeek int32   `json:"dayOfWeek"`
	Open      *string `json:"open"`
	Close     *string `json:"close"`
	DayOff    bool    `json:"dayOff"`
}

type CatalogSection struct {
	ID     string  `json:"id"`
	NameKk *string `json:"nameKk"`
	NameRu *string `json:"nameRu"`
	NameEn *string `json:"nameEn"`
}

type CatalogMenuItem struct {
	ID              string           `json:"id"`
	SectionID       *string          `json:"sectionId"`
	CategoryKey     *string          `json:"categoryKey"`
	NameKk          *string          `json:"nameKk"`
	NameRu          *string          `json:"nameRu"`
	NameEn          *string          `json:"nameEn"`
	DescriptionKk   *string          `json:"descriptionKk"`
	DescriptionRu   *string          `json:"descriptionRu"`
	DescriptionEn   *string          `json:"descriptionEn"`
	ImageURL        *string          `json:"imageUrl"`
	Price           decimal.Decimal  `json:"price"`
	OriginalPrice   *decimal.Decimal `json:"originalPrice"`
	Rating          *decimal.Decimal `json:"rating"`
	ReviewsCount    int32            `json:"reviewsCount"`
	Popular         bool             `json:"popular"`
	PreparationTime *int32           `json:"preparationTime"`
	Weight          *string          `json:"weight"`
	OptionsEnabled  bool             `json:"optionsEnabled"`
}
