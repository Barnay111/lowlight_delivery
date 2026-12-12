package service

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/store"
)

// QR menu at the table ("dine_in"):
//
//  1. Each table carries an unguessable token; its QR code opens PublicBaseURL/t/<token>.
//  2. The guest (an anonymous guest JWT is enough) orders through the same server-priced path
//     as delivery, and pays online. Like any online order it reaches the kitchen only once paid.
//  3. The kitchen moves it to "ready"; the venue's devices get it over the WebSocket together
//     with the table number, so the waiter knows where to carry it, and marks it "delivered"
//     (served) at the table.

// dineInPaymentAllowed: a table order is paid before it is cooked, so only online methods apply.
func dineInPaymentAllowed(method string) bool { return requiresOnlinePayment(method) }

func newQRToken() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b) // crypto/rand never fails on supported platforms
	return hex.EncodeToString(b)
}

func normalizeQRToken(token string) (string, error) {
	token = strings.ToLower(strings.TrimSpace(token))
	if len(token) < 16 || len(token) > 64 {
		return "", apperr.NotFound("Table not found")
	}
	for _, c := range token {
		if !(c >= '0' && c <= '9' || c >= 'a' && c <= 'f') {
			return "", apperr.NotFound("Table not found")
		}
	}
	return token, nil
}

func (s *Service) tableQRURL(t *store.RestaurantTable) string {
	return s.cfg.PublicBaseURL + "/t/" + t.QRToken
}

func (s *Service) activeTableByToken(ctx context.Context, token string) (*store.RestaurantTable, error) {
	token, err := normalizeQRToken(token)
	if err != nil {
		return nil, err
	}
	t, err := store.GetActiveTableByToken(ctx, s.pool, token)
	if err != nil {
		return nil, orNotFound(err, "Table not found")
	}
	return t, nil
}

// --- Guest side ---------------------------------------------------------------------------------

type TableMenuResponse struct {
	Table TableInfo                `json:"table"`
	Menu  RestaurantDetailResponse `json:"menu"`
	// Methods the guest may pay with at this table.
	PaymentMethods []string `json:"paymentMethods"`
}

type TableInfo struct {
	ID          string `json:"id"`
	TableNumber string `json:"tableNumber"`
}

// TableMenu is what a scanned QR code shows: which table this is and the venue's menu.
func (s *Service) TableMenu(ctx context.Context, token string) (*TableMenuResponse, error) {
	t, err := s.activeTableByToken(ctx, token)
	if err != nil {
		return nil, err
	}
	menu, err := s.RestaurantDetail(ctx, t.CafeID)
	if err != nil {
		return nil, err
	}
	return &TableMenuResponse{
		Table:          TableInfo{ID: t.ID.String(), TableNumber: t.TableNumber},
		Menu:           *menu,
		PaymentMethods: []string{"kaspi_pay", "halyk_epay"},
	}, nil
}

type TableOrderRequest struct {
	PaymentMethod string             `json:"paymentMethod"`
	CustomerName  *string            `json:"customerName"` // optional: "Гость" when empty
	Notes         *string            `json:"notes"`
	Items         []OrderItemRequest `json:"items"`
}

// CreateTableOrder places an order to the scanned table. The returned paymentUrl is where the
// guest pays; the kitchen sees the order only after the payment is confirmed.
func (s *Service) CreateTableOrder(ctx context.Context, userID uuid.UUID, token string, req TableOrderRequest) (*OrderResponse, error) {
	if !dineInPaymentAllowed(req.PaymentMethod) {
		return nil, apperr.BadRequest("Table orders are paid online: kaspi_pay or halyk_epay")
	}
	t, err := s.activeTableByToken(ctx, token)
	if err != nil {
		return nil, err
	}
	name := "Гость"
	if req.CustomerName != nil && strings.TrimSpace(*req.CustomerName) != "" {
		name = strings.TrimSpace(*req.CustomerName)
	}
	var order *store.Order
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		o, err := s.createOrder(ctx, tx, userID, CreateOrderRequest{
			CafeID: t.CafeID.String(), OrderType: "dine_in", PaymentMethod: req.PaymentMethod,
			CustomerName: name, Notes: req.Notes, Items: req.Items, table: t,
		})
		if err != nil {
			return err
		}
		if s.cfg.PaymentDemoCheckout {
			url := s.tableQRURL(t) + "?pay=" + o.ID.String()
			o.PaymentURL = &url
			if err := store.UpdateOrder(ctx, tx, o); err != nil {
				return err
			}
		}
		order = o
		return nil
	})
	if err != nil {
		return nil, err
	}
	// Online-only, so never visible to the kitchen yet: ConfirmPayment takes it from here.
	return s.toOrderResponse(ctx, s.pool, order)
}

// DemoPay stands in for the payment provider's callback while PAYMENT_DEMO_CHECKOUT is on.
func (s *Service) DemoPay(ctx context.Context, userID, orderID uuid.UUID) (*OrderResponse, error) {
	if !s.cfg.PaymentDemoCheckout {
		return nil, apperr.NotFound("Demo checkout is disabled")
	}
	o, err := store.GetOrder(ctx, s.pool, orderID)
	if err != nil {
		return nil, orNotFound(err, "Order not found: %s", orderID)
	}
	if o.UserID != userID {
		return nil, apperr.Forbidden("This order does not belong to you")
	}
	if o.OrderType != "dine_in" {
		return nil, apperr.Conflict("Demo checkout is only for table orders")
	}
	if o.PaymentStatus == "paid" {
		return s.toOrderResponse(ctx, s.pool, o)
	}
	if o.Status == "cancelled" {
		return nil, apperr.Conflict("Order is cancelled")
	}
	return s.ConfirmPayment(ctx, orderID, "paid")
}

// --- Staff side ---------------------------------------------------------------------------------

type StaffTableResponse struct {
	ID          string `json:"id"`
	TableNumber string `json:"tableNumber"`
	Capacity    int32  `json:"capacity"`
	QRToken     string `json:"qrToken"`
	QRURL       string `json:"qrUrl"` // encode this in the printed QR code
}

type TableUpsertRequest struct {
	TableNumber string `json:"tableNumber"`
	Capacity    *int32 `json:"capacity"`
}

func (s *Service) toStaffTable(t *store.RestaurantTable) StaffTableResponse {
	return StaffTableResponse{ID: t.ID.String(), TableNumber: t.TableNumber, Capacity: t.Capacity,
		QRToken: t.QRToken, QRURL: s.tableQRURL(t)}
}

func (s *Service) StaffTables(ctx context.Context, ownerID uuid.UUID) ([]StaffTableResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	tables, err := store.ListActiveTables(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	out := make([]StaffTableResponse, 0, len(tables))
	for _, t := range tables {
		out = append(out, s.toStaffTable(t))
	}
	return out, nil
}

func (s *Service) CreateTable(ctx context.Context, ownerID uuid.UUID, req TableUpsertRequest) (*StaffTableResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	number := strings.TrimSpace(req.TableNumber)
	if err := s.ensureTableNumberFree(ctx, r.ID, number, nil); err != nil {
		return nil, err
	}
	t := &store.RestaurantTable{CafeID: r.ID, TableNumber: number, Capacity: 2, Active: true, QRToken: newQRToken()}
	if req.Capacity != nil {
		t.Capacity = *req.Capacity
	}
	if err := store.InsertTable(ctx, s.pool, t); err != nil {
		return nil, err
	}
	out := s.toStaffTable(t)
	return &out, nil
}

func (s *Service) UpdateTable(ctx context.Context, ownerID, tableID uuid.UUID, req TableUpsertRequest) (*StaffTableResponse, error) {
	t, err := s.ownedTable(ctx, ownerID, tableID)
	if err != nil {
		return nil, err
	}
	number := strings.TrimSpace(req.TableNumber)
	if err := s.ensureTableNumberFree(ctx, t.CafeID, number, &t.ID); err != nil {
		return nil, err
	}
	t.TableNumber = number
	if req.Capacity != nil {
		t.Capacity = *req.Capacity
	}
	if err := store.UpdateTable(ctx, s.pool, t); err != nil {
		return nil, err
	}
	out := s.toStaffTable(t)
	return &out, nil
}

// RotateTableQR invalidates the printed code (e.g. a photo of it leaked); reprint the new one.
func (s *Service) RotateTableQR(ctx context.Context, ownerID, tableID uuid.UUID) (*StaffTableResponse, error) {
	t, err := s.ownedTable(ctx, ownerID, tableID)
	if err != nil {
		return nil, err
	}
	t.QRToken = newQRToken()
	if err := store.UpdateTable(ctx, s.pool, t); err != nil {
		return nil, err
	}
	out := s.toStaffTable(t)
	return &out, nil
}

// DeleteTable retires the table: its QR code stops working, but past orders and reservations
// keep pointing at it.
func (s *Service) DeleteTable(ctx context.Context, ownerID, tableID uuid.UUID) error {
	t, err := s.ownedTable(ctx, ownerID, tableID)
	if err != nil {
		return err
	}
	t.Active = false
	return store.UpdateTable(ctx, s.pool, t)
}

func (s *Service) ownedTable(ctx context.Context, ownerID, tableID uuid.UUID) (*store.RestaurantTable, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	t, err := store.GetTable(ctx, s.pool, tableID)
	if err != nil {
		return nil, orNotFound(err, "Table not found: %s", tableID)
	}
	if !t.Active {
		return nil, apperr.NotFound("Table not found: %s", tableID)
	}
	if t.CafeID != r.ID {
		return nil, apperr.Forbidden("This table does not belong to your restaurant")
	}
	return t, nil
}

func (s *Service) ensureTableNumberFree(ctx context.Context, cafeID uuid.UUID, number string, except *uuid.UUID) error {
	taken, err := store.ActiveTableNumberTaken(ctx, s.pool, cafeID, number, except)
	if err != nil {
		return err
	}
	if taken {
		return apperr.Conflict("Стол «%s» уже есть", number)
	}
	return nil
}
