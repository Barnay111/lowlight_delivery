// Package store maps the Postgres tables to Go structs and holds every SQL query.
// Functions take a db.DBTX so they run on the pool or inside a transaction alike.
package store

import (
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/shopspring/decimal"
)

// ErrNotFound is returned by single-row lookups that match nothing.
var ErrNotFound = errors.New("not found")

func notFound(err error) error {
	if errors.Is(err, pgx.ErrNoRows) {
		return ErrNotFound
	}
	return err
}

type Client struct {
	ID                 uuid.UUID
	Email              *string
	PasswordHash       *string
	GoogleSub          *string
	FullName           *string
	Phone              *string
	TelegramChatID     *int64
	Anonymous          bool
	Role               string
	LoyaltyPoints      decimal.Decimal
	FCMToken           *string
	NotifyOrderUpdates bool
	NotifyPromotions   bool
	ConsentVersion     *string
	ConsentAcceptedAt  *time.Time
	CreatedAt          time.Time
	UpdatedAt          time.Time
}

type Restaurant struct {
	ID                      uuid.UUID
	OwnerID                 *uuid.UUID
	NameKk, NameRu, NameEn  *string
	DescriptionKk           *string
	DescriptionRu           *string
	DescriptionEn           *string
	ImageURL                *string
	ImageKey                *string
	BannerURL               *string
	Address, Phone, City    *string
	Rating                  *decimal.Decimal
	CuisineTags             []string
	Latitude, Longitude     *decimal.Decimal
	DeliveryTimeMin         *int32
	DeliveryTimeMax         *int32
	DeliveryFee             *decimal.Decimal
	MinimumOrder            *decimal.Decimal
	FreeDeliveryThreshold   *decimal.Decimal
	Open                    bool
	Status                  string
	Slug                    *string
	AppKey                  *string
	KaspiLink               *string
	ModerationStatus        string
	RequisitesURL           *string
	DeliveryEnabled         bool
	OwnCouriers             bool // the venue delivers with its own couriers
	PickupEnabled           bool
	BookingEnabled          bool
	CertificatesEnabled     bool
	IikoEnabled             bool
	IikoAPILogin            *string
	IikoOrganizationID      *string
	IikoTerminalGroupID     *string
	IikoDeliveryOrderTypeID *string
	IikoPickupOrderTypeID   *string
	IikoCashPaymentTypeID   *string
	IikoCardPaymentTypeID   *string
	CreatedAt, UpdatedAt    time.Time
}

// DisplayName prefers Russian, then Kazakh.
func (r *Restaurant) DisplayName() *string {
	if r.NameRu != nil {
		return r.NameRu
	}
	return r.NameKk
}

type Category struct {
	ID          uuid.UUID
	CafeID      *uuid.UUID
	NameKk      *string
	NameRu      *string
	NameEn      *string
	IconURL     *string
	SortOrder   *int32
	HomeVisible bool
	Active      bool
	CreatedAt   time.Time
}

type MenuItem struct {
	ID               uuid.UUID
	CafeID           uuid.UUID
	CategoryID       *uuid.UUID
	NameKk           *string
	NameRu           *string
	NameEn           *string
	DescriptionKk    *string
	DescriptionRu    *string
	DescriptionEn    *string
	ImageURL         *string
	ImageKey         *string
	Price            decimal.Decimal
	OriginalPrice    *decimal.Decimal
	Available        bool
	Popular          bool
	StopList         bool
	PreparationTime  *int32
	RatingPercentage *int32
	ReviewsCount     *int32
	TagBadge         *string
	SortOrder        *int32
	IikoItemID       *string
	CreatedAt        time.Time
	UpdatedAt        time.Time
}

// Orderable: always check both flags together, never just one.
func (m *MenuItem) Orderable() bool { return m.Available && !m.StopList }

// SnapshotName is the name frozen on order lines: Russian, else Kazakh.
func (m *MenuItem) SnapshotName() string {
	if m.NameRu != nil {
		return *m.NameRu
	}
	if m.NameKk != nil {
		return *m.NameKk
	}
	return ""
}

type WorkingHours struct {
	ID        uuid.UUID
	CafeID    uuid.UUID
	DayOfWeek int32 // 0 = Sunday ... 6 = Saturday
	OpenTime  pgtype.Time
	CloseTime pgtype.Time
	DayOff    bool
}

type Order struct {
	ID                  uuid.UUID
	CafeID              uuid.UUID
	UserID              uuid.UUID
	OrderType           string
	Status              string
	PaymentMethod       string
	PaymentStatus       string
	PaymentURL          *string
	PaymentProvider     *string
	CustomerName        string
	CustomerPhone       string
	DeliveryAddress     *string
	Notes               *string
	ItemsTotal          decimal.Decimal
	DeliveryFee         decimal.Decimal
	TotalAmount         decimal.Decimal
	BonusSpent          decimal.Decimal
	BonusEarned         decimal.Decimal
	BonusAccrualPercent *decimal.Decimal
	IikoOrderID         *string
	IikoCorrelationID   *string
	IikoStatus          string
	IikoErrorMessage    *string
	CourierID           *uuid.UUID
	CourierAssignedAt   *time.Time
	PickedUpAt          *time.Time
	DeliveredAt         *time.Time
	CourierCommission   *decimal.Decimal
	DeliveryLatitude    *decimal.Decimal
	DeliveryLongitude   *decimal.Decimal
	DeliveryDistanceKm  *decimal.Decimal
	SmallOrderFee       decimal.Decimal
	SurgeMultiplier     decimal.Decimal
	CourierFee          *decimal.Decimal
	TableID             *uuid.UUID // dine_in only: the table the QR code was scanned at
	TableNumber         *string    // snapshot, so a renamed table does not confuse the waiter
	CreatedAt           time.Time
	UpdatedAt           time.Time

	Items []OrderItem
}

type OrderItem struct {
	ID            uuid.UUID
	OrderID       uuid.UUID
	MenuItemID    *uuid.UUID
	NameSnapshot  string
	PriceSnapshot decimal.Decimal
	Quantity      int32
}

type RefreshToken struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	TokenHash string
	ExpiresAt time.Time
	Revoked   bool
}

type Favorite struct {
	ID     uuid.UUID
	UserID uuid.UUID
	CafeID uuid.UUID
}

type RestaurantTable struct {
	ID          uuid.UUID
	CafeID      uuid.UUID
	TableNumber string
	Capacity    int32
	Active      bool
	QRToken     string
}

type Reservation struct {
	ID              uuid.UUID
	CafeID          uuid.UUID
	TableID         uuid.UUID
	UserID          uuid.UUID
	CustomerName    string
	CustomerPhone   string
	ReservationDate time.Time
	ReservationTime pgtype.Time
	DurationMinutes int32
	GuestsCount     int32
	Status          string
	Notes           *string
	CreatedAt       time.Time
	UpdatedAt       time.Time
}

type GroupOrder struct {
	ID         uuid.UUID
	CafeID     uuid.UUID
	HostUserID uuid.UUID
	Status     string
	CreatedAt  time.Time
	UpdatedAt  time.Time
}

type GroupOrderItem struct {
	ID           uuid.UUID
	GroupOrderID uuid.UUID
	UserID       uuid.UUID
	UserName     string
	MenuItemID   uuid.UUID
	Quantity     int32
	CreatedAt    time.Time
}

type LoyaltyProgram struct {
	RestaurantID         uuid.UUID
	Enabled              bool
	AccrualPercent       decimal.Decimal
	MaxRedeemPercent     decimal.Decimal
	InactivityExpiryDays int32
	RulesUpdatedAt       time.Time
}

type LoyaltyAccount struct {
	ID             uuid.UUID
	ClientID       uuid.UUID
	RestaurantID   uuid.UUID
	Balance        decimal.Decimal
	LifetimeEarned decimal.Decimal
	LastActivityAt time.Time
}

type LoyaltyTransaction struct {
	ID        uuid.UUID
	AccountID uuid.UUID
	OrderID   *uuid.UUID
	Type      string
	Amount    decimal.Decimal
}

const (
	TxAccrual          = "accrual"
	TxAccrualReversal  = "accrual_reversal"
	TxRedemption       = "redemption"
	TxRedemptionRefund = "redemption_refund"
	TxExpiry           = "expiry"
)

type CourierProfile struct {
	ClientID          uuid.UUID
	OnShift           bool
	Latitude          *decimal.Decimal
	Longitude         *decimal.Decimal
	LocationUpdatedAt *time.Time
}
