package api

import (
	"regexp"
	"strings"
	"unicode/utf8"

	"github.com/shopspring/decimal"

	"lowlight/backend/internal/service"
)

// Request validation, mirroring the former bean-validation annotations. Each Validate
// returns "field: message" strings; an empty result means the body is valid.

type checks []string

func (c *checks) add(field, msg string) { *c = append(*c, field+": "+msg) }

func (c *checks) notBlank(field, v string) bool {
	if strings.TrimSpace(v) == "" {
		c.add(field, "must not be blank")
		return false
	}
	return true
}

func (c *checks) pattern(field, v string, re *regexp.Regexp, msg string) {
	if v != "" && !re.MatchString(v) {
		c.add(field, msg)
	}
}

var (
	emailRe         = regexp.MustCompile(`^[^@\s]+@[^@\s]+$`)
	e164Re          = regexp.MustCompile(`^\+[1-9]\d{6,14}$`)
	otpChannelRe    = regexp.MustCompile(`^(telegram|sms|whatsapp)$`)
	otpCodeRe       = regexp.MustCompile(`^\d{4}$`)
	passwordCharsRe = regexp.MustCompile(`^[\x21-\x7E]+$`)
	letterRe        = regexp.MustCompile(`[A-Za-z]`)
	digitRe         = regexp.MustCompile(`\d`)
	orderTypeRe     = regexp.MustCompile(`^(delivery|pickup)$`)
	paymentRe       = regexp.MustCompile(`^(cash|kaspi|kaspi_pay|halyk_epay)$`)
	groupPaymentRe  = regexp.MustCompile(`^(cash|kaspi)$`)
	dineInPaymentRe = regexp.MustCompile(`^(kaspi_pay|halyk_epay)$`)
	orderStatusRe   = regexp.MustCompile(`^(pending|confirmed|preparing|ready|delivering|delivered|cancelled)$`)
	moderationRe    = regexp.MustCompile(`^(approved|rejected)$`)
	paymentResultRe = regexp.MustCompile(`^(paid|failed)$`)
)

const e164Msg = "must be E.164, e.g. +77071234567"

type registerReq struct{ service.RegisterRequest }

func (r *registerReq) Validate() []string {
	var c checks
	if c.notBlank("email", r.Email) {
		c.pattern("email", r.Email, emailRe, "must be a well-formed email address")
	}
	if c.notBlank("password", r.Password) {
		n := utf8.RuneCountInString(r.Password)
		if n < 8 || n > 64 {
			c.add("password", "size must be between 8 and 64")
		}
		if !passwordCharsRe.MatchString(r.Password) || !letterRe.MatchString(r.Password) || !digitRe.MatchString(r.Password) {
			c.add("password", "must be 8-64 Latin letters, digits or symbols with at least one letter and one digit")
		}
	}
	c.notBlank("fullName", r.FullName)
	if c.notBlank("consentVersion", r.ConsentVersion) && utf8.RuneCountInString(r.ConsentVersion) > 32 {
		c.add("consentVersion", "size must be between 0 and 32")
	}
	return c
}

type loginReq struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

func (r *loginReq) Validate() []string {
	var c checks
	if c.notBlank("email", r.Email) {
		c.pattern("email", r.Email, emailRe, "must be a well-formed email address")
	}
	c.notBlank("password", r.Password)
	return c
}

type googleReq struct {
	IDToken string `json:"idToken"`
}

func (r *googleReq) Validate() []string {
	var c checks
	c.notBlank("idToken", r.IDToken)
	return c
}

type otpSendReq struct {
	Phone   string `json:"phone"`
	Channel string `json:"channel"`
}

func (r *otpSendReq) Validate() []string {
	var c checks
	if c.notBlank("phone", r.Phone) {
		c.pattern("phone", r.Phone, e164Re, e164Msg)
	}
	if c.notBlank("channel", r.Channel) {
		c.pattern("channel", r.Channel, otpChannelRe, `must match "^(telegram|sms|whatsapp)$"`)
	}
	return c
}

type otpVerifyReq struct {
	Phone string `json:"phone"`
	Code  string `json:"code"`
}

func (r *otpVerifyReq) Validate() []string {
	var c checks
	if c.notBlank("phone", r.Phone) {
		c.pattern("phone", r.Phone, e164Re, e164Msg)
	}
	if c.notBlank("code", r.Code) {
		c.pattern("code", r.Code, otpCodeRe, `must match "^\d{4}$"`)
	}
	return c
}

type refreshReq struct {
	RefreshToken string `json:"refreshToken"`
}

func (r *refreshReq) Validate() []string {
	var c checks
	c.notBlank("refreshToken", r.RefreshToken)
	return c
}

type createOrderReq struct{ service.CreateOrderRequest }

func (r *createOrderReq) Validate() []string {
	var c checks
	c.notBlank("cafeId", r.CafeID)
	if c.notBlank("orderType", r.OrderType) {
		c.pattern("orderType", r.OrderType, orderTypeRe, `must match "delivery|pickup"`)
	}
	if c.notBlank("paymentMethod", r.PaymentMethod) {
		c.pattern("paymentMethod", r.PaymentMethod, paymentRe, `must match "cash|kaspi|kaspi_pay|halyk_epay"`)
	}
	c.notBlank("customerName", r.CustomerName)
	c.notBlank("customerPhone", r.CustomerPhone)
	if len(r.Items) == 0 {
		c.add("items", "must not be empty")
	}
	for i, it := range r.Items {
		if strings.TrimSpace(it.MenuItemID) == "" {
			c.add("items["+itoa(i)+"].menuItemId", "must not be blank")
		}
	}
	if r.BonusToSpend != nil && r.BonusToSpend.Sign() < 0 {
		c.add("bonusToSpend", "must be greater than or equal to 0")
	}
	return c
}

type completeGroupReq struct {
	service.CompleteGroupOrderRequest
}

func (r *completeGroupReq) Validate() []string {
	var c checks
	if c.notBlank("orderType", r.OrderType) {
		c.pattern("orderType", r.OrderType, orderTypeRe, `must match "delivery|pickup"`)
	}
	if c.notBlank("paymentMethod", r.PaymentMethod) {
		c.pattern("paymentMethod", r.PaymentMethod, groupPaymentRe, `must match "cash|kaspi"`)
	}
	c.notBlank("customerName", r.CustomerName)
	c.notBlank("customerPhone", r.CustomerPhone)
	return c
}

type cafeIDReq struct {
	CafeID string `json:"cafeId"`
}

func (r *cafeIDReq) Validate() []string {
	var c checks
	c.notBlank("cafeId", r.CafeID)
	return c
}

type groupItemReq struct {
	service.UpsertGroupOrderItemRequest
}

func (r *groupItemReq) Validate() []string {
	var c checks
	c.notBlank("menuItemId", r.MenuItemID)
	c.notBlank("userName", r.UserName)
	return c
}

type quoteReq struct{ service.DeliveryQuoteRequest }

func (r *quoteReq) Validate() []string {
	var c checks
	c.notBlank("cafeId", r.CafeID)
	if r.ItemsTotal != nil && r.ItemsTotal.Sign() < 0 {
		c.add("itemsTotal", "must be greater than or equal to 0")
	}
	return c
}

type reservationReq struct {
	service.CreateReservationRequest
}

func (r *reservationReq) Validate() []string {
	var c checks
	c.notBlank("cafeId", r.CafeID)
	c.notBlank("tableId", r.TableID)
	c.notBlank("customerName", r.CustomerName)
	c.notBlank("customerPhone", r.CustomerPhone)
	if r.Date == nil || r.Date.IsZero() {
		c.add("date", "must not be null")
	}
	if r.Time == nil || !r.Time.Valid {
		c.add("time", "must not be null")
	}
	if r.GuestsCount < 1 {
		c.add("guestsCount", "must be greater than or equal to 1")
	}
	return c
}

type onboardReq struct {
	service.OnboardRestaurantRequest
}

func (r *onboardReq) Validate() []string {
	var c checks
	c.notBlank("nameRu", r.NameRu)
	c.notBlank("address", r.Address)
	c.notBlank("phone", r.Phone)
	return c
}

type moderationReq struct {
	Status string `json:"status"`
}

func (r *moderationReq) Validate() []string {
	var c checks
	if !moderationRe.MatchString(r.Status) {
		c.add("status", `must match "approved|rejected"`)
	}
	return c
}

type orderStatusReq struct {
	Status string `json:"status"`
}

func (r *orderStatusReq) Validate() []string {
	var c checks
	if !orderStatusRe.MatchString(r.Status) {
		c.add("status", `must match "pending|confirmed|preparing|ready|delivering|delivered|cancelled"`)
	}
	return c
}

type paymentWebhookReq struct {
	OrderID string `json:"orderId"`
	Status  string `json:"status"`
}

func (r *paymentWebhookReq) Validate() []string {
	var c checks
	c.notBlank("orderId", r.OrderID)
	if c.notBlank("status", r.Status) {
		c.pattern("status", r.Status, paymentResultRe, `must match "paid|failed"`)
	}
	return c
}

type menuItemReq struct{ service.MenuItemUpsertRequest }

func (r *menuItemReq) Validate() []string {
	var c checks
	if r.Price == nil {
		c.add("price", "must not be null")
	} else if r.Price.Sign() < 0 {
		c.add("price", "must be greater than or equal to 0")
	}
	return c
}

type loyaltyProgramReq struct {
	service.LoyaltyProgramUpsertRequest
}

func (r *loyaltyProgramReq) Validate() []string {
	var c checks
	between := func(field string, v *decimal.Decimal, lo, hi int64) {
		if v == nil {
			c.add(field, "must not be null")
			return
		}
		if v.LessThan(decimal.NewFromInt(lo)) {
			c.add(field, "must be greater than or equal to "+itoa(int(lo)))
		}
		if v.GreaterThan(decimal.NewFromInt(hi)) {
			c.add(field, "must be less than or equal to "+itoa(int(hi)))
		}
	}
	between("accrualPercent", r.AccrualPercent, 0, 30)
	between("maxRedeemPercent", r.MaxRedeemPercent, 0, 100)
	if r.InactivityExpiryDays < 30 {
		c.add("inactivityExpiryDays", "must be greater than or equal to 30")
	}
	if r.InactivityExpiryDays > 365 {
		c.add("inactivityExpiryDays", "must be less than or equal to 365")
	}
	return c
}

type locationReq struct {
	Latitude  *decimal.Decimal `json:"latitude"`
	Longitude *decimal.Decimal `json:"longitude"`
}

func (r *locationReq) Validate() []string {
	var c checks
	check := func(field string, v *decimal.Decimal, limit int64) {
		if v == nil {
			c.add(field, "must not be null")
		} else if v.Abs().GreaterThan(decimal.NewFromInt(limit)) {
			c.add(field, "must be between -"+itoa(int(limit))+" and "+itoa(int(limit)))
		}
	}
	check("latitude", r.Latitude, 90)
	check("longitude", r.Longitude, 180)
	return c
}

func itoa(i int) string {
	return decimal.NewFromInt(int64(i)).String()
}
