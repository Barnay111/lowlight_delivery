// Package iiko is the iikoCloud (iikoTransport) API client: access tokens, dictionaries,
// nomenclature and delivery-order creation.
package iiko

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/redis/go-redis/v9"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
)

type Config struct {
	BaseURL         string
	DefaultAPILogin string
	ConnectTimeout  time.Duration
	ReadTimeout     time.Duration
	TokenCacheTTL   time.Duration
}

type Client struct {
	cfg   Config
	http  *http.Client
	redis *redis.Client // optional

	mu    sync.Mutex
	local map[string]cachedToken // fallback when Redis is unavailable
}

type cachedToken struct {
	token     string
	expiresAt time.Time
}

func NewClient(cfg Config, rdb *redis.Client) *Client {
	transport := http.DefaultTransport.(*http.Transport).Clone()
	transport.DialContext = (&net.Dialer{Timeout: cfg.ConnectTimeout}).DialContext
	return &Client{
		cfg:   cfg,
		http:  &http.Client{Timeout: cfg.ReadTimeout, Transport: transport},
		redis: rdb,
		local: map[string]cachedToken{},
	}
}

// ResolveAPILogin picks the restaurant's own login, else the global default.
func (c *Client) ResolveAPILogin(custom *string) (string, error) {
	if custom != nil && strings.TrimSpace(*custom) != "" {
		return strings.TrimSpace(*custom), nil
	}
	if strings.TrimSpace(c.cfg.DefaultAPILogin) != "" {
		return strings.TrimSpace(c.cfg.DefaultAPILogin), nil
	}
	return "", apperr.BadRequest("iiko API login is not configured for this restaurant and no default is set")
}

// AccessToken returns a cached token (Redis, then memory) or requests a new one.
func (c *Client) AccessToken(ctx context.Context, apiLogin *string) (string, error) {
	login, err := c.ResolveAPILogin(apiLogin)
	if err != nil {
		return "", err
	}
	cacheKey := "iiko:token:" + login
	if c.redis != nil {
		if cached, err := c.redis.Get(ctx, cacheKey).Result(); err == nil && cached != "" {
			return cached, nil
		} else if err != nil && !errors.Is(err, redis.Nil) {
			slog.Warn("Redis error while fetching iiko token, falling back to local cache", "err", err)
		}
	}
	c.mu.Lock()
	local, ok := c.local[login]
	c.mu.Unlock()
	if ok && time.Now().Before(local.expiresAt) {
		return local.token, nil
	}

	slog.Info("Requesting new iikoCloud access token", "login", mask(login))
	token, err := c.requestToken(ctx, login)
	if err != nil {
		return "", err
	}
	ttl := c.cfg.TokenCacheTTL
	if ttl < 5*time.Minute {
		ttl = 5 * time.Minute
	}
	if c.redis != nil {
		if err := c.redis.Set(ctx, cacheKey, token, ttl).Err(); err != nil {
			slog.Warn("Failed to cache iiko token in Redis", "err", err)
		}
	}
	c.mu.Lock()
	c.local[login] = cachedToken{token: token, expiresAt: time.Now().Add(ttl)}
	c.mu.Unlock()
	return token, nil
}

func (c *Client) requestToken(ctx context.Context, login string) (string, error) {
	var resp struct {
		Token string `json:"token"`
	}
	body := map[string]string{"apiLogin": login}
	// /api/1/access_token is the standard endpoint; /api/v2 is tried as a fallback.
	err := c.post(ctx, "/api/1/access_token", "", body, &resp)
	if err == nil && resp.Token != "" {
		return resp.Token, nil
	}
	if err != nil {
		slog.Warn("/api/1/access_token failed, attempting /api/v2/access_token fallback", "err", err)
		if err2 := c.post(ctx, "/api/v2/access_token", "", body, &resp); err2 != nil {
			slog.Error("All iiko token endpoints failed", "err", err2)
			return "", apperr.BadRequest("iiko authentication failed: %s", err2.Error())
		}
		if resp.Token != "" {
			return resp.Token, nil
		}
	}
	return "", apperr.BadRequest("iiko server returned empty access token")
}

func (c *Client) post(ctx context.Context, path, token string, body, out any) error {
	payload, err := json.Marshal(body)
	if err != nil {
		return err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, strings.TrimSuffix(c.cfg.BaseURL, "/")+path, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	respBody, err := io.ReadAll(io.LimitReader(resp.Body, 32<<20))
	if err != nil {
		return err
	}
	if resp.StatusCode >= 300 {
		return apperr.BadRequest("iiko %s returned HTTP %d: %s", path, resp.StatusCode, string(respBody))
	}
	if out == nil || len(respBody) == 0 {
		return nil
	}
	return json.Unmarshal(respBody, out)
}

func (c *Client) authedPost(ctx context.Context, apiLogin *string, path string, body, out any) error {
	token, err := c.AccessToken(ctx, apiLogin)
	if err != nil {
		return err
	}
	return c.post(ctx, path, token, body, out)
}

// --- Dictionaries -------------------------------------------------------------------------

type Organization struct {
	ID                string           `json:"id"`
	Name              *string          `json:"name"`
	Country           *string          `json:"country"`
	RestaurantAddress *string          `json:"restaurantAddress"`
	Latitude          *decimal.Decimal `json:"latitude"`
	Longitude         *decimal.Decimal `json:"longitude"`
	UseUserving       *bool            `json:"useUserving"`
}

func (c *Client) Organizations(ctx context.Context, apiLogin *string) ([]Organization, error) {
	var resp struct {
		Organizations []Organization `json:"organizations"`
	}
	body := map[string]any{"organizationIds": nil, "returnAdditionalInfo": false, "includeDisabled": false}
	if err := c.authedPost(ctx, apiLogin, "/api/1/organizations", body, &resp); err != nil {
		return nil, err
	}
	return orEmpty(resp.Organizations), nil
}

type TerminalGroup struct {
	ID             string  `json:"id"`
	OrganizationID *string `json:"organizationId"`
	Name           *string `json:"name"`
	Address        *string `json:"address"`
	TimeZone       *string `json:"timeZone"`
}

type TerminalGroupsByOrg struct {
	OrganizationID string          `json:"organizationId"`
	Items          []TerminalGroup `json:"items"`
}

func (c *Client) TerminalGroups(ctx context.Context, apiLogin *string, orgIDs []string) ([]TerminalGroupsByOrg, error) {
	var resp struct {
		TerminalGroups []TerminalGroupsByOrg `json:"terminalGroups"`
	}
	body := map[string]any{"organizationIds": orgIDs, "includeDisabled": false}
	if err := c.authedPost(ctx, apiLogin, "/api/1/terminal_groups", body, &resp); err != nil {
		return nil, err
	}
	return orEmpty(resp.TerminalGroups), nil
}

type OrderType struct {
	ID               string  `json:"id"`
	Name             *string `json:"name"`
	OrderServiceType *string `json:"orderServiceType"` // "DeliveryByCourier", "DeliveryByPickUp"
}

type OrderTypesByOrg struct {
	OrganizationID string      `json:"organizationId"`
	Items          []OrderType `json:"items"`
}

func (c *Client) OrderTypes(ctx context.Context, apiLogin *string, orgIDs []string) ([]OrderTypesByOrg, error) {
	var resp struct {
		OrderTypes []OrderTypesByOrg `json:"orderTypes"`
	}
	if err := c.authedPost(ctx, apiLogin, "/api/1/deliveries/order_types", map[string]any{"organizationIds": orgIDs}, &resp); err != nil {
		return nil, err
	}
	return orEmpty(resp.OrderTypes), nil
}

type PaymentType struct {
	ID                      string  `json:"id"`
	Code                    *string `json:"code"`
	Name                    *string `json:"name"`
	Comment                 *string `json:"comment"`
	Combinable              *bool   `json:"combinable"`
	IsApplicableForDelivery *bool   `json:"isApplicableForDelivery"`
	IsApplicableForPayment  *bool   `json:"isApplicableForPayment"`
	PaymentTypeKind         *string `json:"paymentTypeKind"` // "Cash", "Card"
}

func (c *Client) PaymentTypes(ctx context.Context, apiLogin *string, orgIDs []string) ([]PaymentType, error) {
	var resp struct {
		PaymentTypes []PaymentType `json:"paymentTypes"`
	}
	if err := c.authedPost(ctx, apiLogin, "/api/1/payment_types", map[string]any{"organizationIds": orgIDs}, &resp); err != nil {
		return nil, err
	}
	return orEmpty(resp.PaymentTypes), nil
}

// --- Nomenclature -------------------------------------------------------------------------

type Group struct {
	ID   string `json:"id"`
	Name string `json:"name"`
}

type Product struct {
	ID          string           `json:"id"`
	Name        string           `json:"name"`
	Description *string          `json:"description"`
	Price       *decimal.Decimal `json:"price"`
	ParentGroup string           `json:"parentGroup"`
	Type        string           `json:"type"` // "dish", "good", "modifier"
	ImageLinks  []string         `json:"imageLinks"`
	IsDeleted   bool             `json:"isDeleted"`
}

type Nomenclature struct {
	Groups   []Group   `json:"groups"`
	Products []Product `json:"products"`
}

func (c *Client) Nomenclature(ctx context.Context, apiLogin *string, orgID string) (*Nomenclature, error) {
	var resp Nomenclature
	body := map[string]any{"organizationId": orgID, "startRevision": 0}
	if err := c.authedPost(ctx, apiLogin, "/api/1/nomenclature", body, &resp); err != nil {
		return nil, err
	}
	return &resp, nil
}

// --- Orders -------------------------------------------------------------------------------

type CreateDeliveryRequest struct {
	OrganizationID      string `json:"organizationId,omitempty"`
	TerminalGroupID     string `json:"terminalGroupId,omitempty"`
	CreateOrderSettings *struct {
		TransportToFrontTimeout int `json:"transportToFrontTimeout"`
	} `json:"createOrderSettings,omitempty"`
	Order OrderPayload `json:"order"`
}

type OrderPayload struct {
	ID             string             `json:"id,omitempty"`
	ExternalNumber string             `json:"externalNumber,omitempty"`
	Phone          string             `json:"phone,omitempty"`
	Customer       *CustomerPayload   `json:"customer,omitempty"`
	OrderTypeID    *string            `json:"orderTypeId,omitempty"`
	DeliveryPoint  *DeliveryPoint     `json:"deliveryPoint,omitempty"`
	Comment        *string            `json:"comment,omitempty"`
	Items          []OrderItemPayload `json:"items,omitempty"`
	Payments       []PaymentPayload   `json:"payments,omitempty"`
}

type CustomerPayload struct {
	Name string `json:"name,omitempty"`
}

type DeliveryPoint struct {
	Address Address `json:"address"`
	Comment *string `json:"comment,omitempty"`
}

type Address struct {
	Street struct {
		Name string `json:"name"`
	} `json:"street"`
	House     string `json:"house"`
	Flat      string `json:"flat"`
	Entrance  string `json:"entrance"`
	Floor     string `json:"floor"`
	Doorphone string `json:"doorphone"`
}

type OrderItemPayload struct {
	ProductID string          `json:"productId"`
	Price     decimal.Decimal `json:"price"`
	Type      string          `json:"type"`
	Amount    decimal.Decimal `json:"amount"`
	Comment   string          `json:"comment,omitempty"`
}

type PaymentPayload struct {
	PaymentTypeKind       string          `json:"paymentTypeKind"`
	Sum                   decimal.Decimal `json:"sum"`
	PaymentTypeID         string          `json:"paymentTypeId"`
	IsProcessedExternally bool            `json:"isProcessedExternally"`
}

type CreateDeliveryResponse struct {
	CorrelationID *string `json:"correlationId"`
	OrderInfo     *struct {
		ID             *string `json:"id"`
		CreationStatus *string `json:"creationStatus"` // "InProgress", "Success", "Error"
	} `json:"orderInfo"`
}

func (c *Client) CreateDelivery(ctx context.Context, apiLogin *string, req *CreateDeliveryRequest) (*CreateDeliveryResponse, error) {
	var resp CreateDeliveryResponse
	if err := c.authedPost(ctx, apiLogin, "/api/1/deliveries/create", req, &resp); err != nil {
		return nil, fmt.Errorf("iiko delivery creation failed: %w", err)
	}
	return &resp, nil
}

type CommandStatus struct {
	State            *string `json:"state"` // "InProgress", "Success", "Error"
	ErrorDescription *string `json:"errorDescription"`
}

func (c *Client) CommandStatus(ctx context.Context, apiLogin *string, orgID, correlationID string) (*CommandStatus, error) {
	var resp CommandStatus
	body := map[string]string{"organizationId": orgID, "correlationId": correlationID}
	if err := c.authedPost(ctx, apiLogin, "/api/1/commands/status", body, &resp); err != nil {
		return nil, err
	}
	return &resp, nil
}

func mask(login string) string {
	if len(login) <= 4 {
		return "***"
	}
	return login[:2] + "***" + login[len(login)-2:]
}

func orEmpty[T any](s []T) []T {
	if s == nil {
		return []T{}
	}
	return s
}
