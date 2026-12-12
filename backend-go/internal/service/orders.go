package service

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/store"
)

// Order creation never trusts client-submitted prices: every line is re-read from the menu,
// and unavailable, stop-listed or other-venue dishes are rejected.
//
// Payment gating: orders paid online (kaspi_pay/halyk_epay) reach the kitchen only after
// ConfirmPayment reports success; cash and the static "kaspi" link skip the gate.

var almaty = mustLoadLocation("Asia/Almaty")

func mustLoadLocation(name string) *time.Location {
	loc, err := time.LoadLocation(name)
	if err != nil {
		return time.FixedZone(name, 5*3600)
	}
	return loc
}

func parseID(field, value string) (uuid.UUID, error) {
	id, err := uuid.Parse(strings.TrimSpace(value))
	if err != nil {
		return uuid.Nil, apperr.BadRequest("Invalid %s: %s", field, value)
	}
	return id, nil
}

func requiresOnlinePayment(method string) bool {
	return method == "kaspi_pay" || method == "halyk_epay"
}

func visibleToKitchen(o *store.Order) bool {
	return !requiresOnlinePayment(o.PaymentMethod) || o.PaymentStatus == "paid"
}

type CreateOrderRequest struct {
	CafeID          string             `json:"cafeId"`
	OrderType       string             `json:"orderType"`
	PaymentMethod   string             `json:"paymentMethod"`
	CustomerName    string             `json:"customerName"`
	CustomerPhone   string             `json:"customerPhone"`
	DeliveryAddress *string            `json:"deliveryAddress"`
	Notes           *string            `json:"notes"`
	Items           []OrderItemRequest `json:"items"`
	// Venue bonuses to spend; null or 0 = none. Checked against balance and the venue's limit.
	BonusToSpend *decimal.Decimal `json:"bonusToSpend"`
	// Point picked on the map; prices delivery by distance. Optional.
	DeliveryLatitude  *float64 `json:"deliveryLatitude"`
	DeliveryLongitude *float64 `json:"deliveryLongitude"`

	// Set only by CreateTableOrder (never from JSON): the scanned table of a dine_in order.
	table *store.RestaurantTable
}

type OrderItemRequest struct {
	MenuItemID string `json:"menuItemId"`
	Quantity   int    `json:"quantity"`
}

func (s *Service) CreateOrder(ctx context.Context, userID uuid.UUID, req CreateOrderRequest) (*OrderResponse, error) {
	var order *store.Order
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		var err error
		order, err = s.createOrder(ctx, tx, userID, req)
		return err
	})
	if err != nil {
		return nil, err
	}
	if visibleToKitchen(order) {
		s.afterKitchenVisible(order)
	}
	return s.toOrderResponse(ctx, s.pool, order)
}

func (s *Service) createOrder(ctx context.Context, tx pgx.Tx, userID uuid.UUID, req CreateOrderRequest) (*store.Order, error) {
	cafeID, err := parseID("cafeId", req.CafeID)
	if err != nil {
		return nil, err
	}
	r, err := store.GetRestaurant(ctx, tx, cafeID)
	if err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", cafeID)
	}
	if r.Status != "open" {
		return nil, apperr.Conflict("Restaurant is currently closed")
	}
	if req.OrderType == "delivery" && !deliveryAvailable(r) {
		return nil, apperr.Conflict("Заведение не доставляет, доступен самовывоз")
	}
	if req.OrderType == "pickup" && !r.PickupEnabled {
		return nil, apperr.Conflict("Restaurant does not accept pickup orders")
	}
	if (req.OrderType == "dine_in") != (req.table != nil) {
		return nil, apperr.BadRequest("Table orders are placed by scanning the table's QR code")
	}
	if req.table != nil && req.table.CafeID != cafeID {
		return nil, apperr.Conflict("Table does not belong to this restaurant")
	}

	ids := make([]uuid.UUID, 0, len(req.Items))
	for _, it := range req.Items {
		id, err := parseID("menuItemId", it.MenuItemID)
		if err != nil {
			return nil, err
		}
		ids = append(ids, id)
	}
	menu, err := store.MenuItemsByID(ctx, tx, ids)
	if err != nil {
		return nil, err
	}

	o := &store.Order{
		CafeID: cafeID, UserID: userID, OrderType: req.OrderType, PaymentMethod: req.PaymentMethod,
		CustomerName: req.CustomerName, CustomerPhone: req.CustomerPhone, DeliveryAddress: req.DeliveryAddress,
		Notes: req.Notes, DeliveryFee: decimal.Zero, SmallOrderFee: decimal.Zero, SurgeMultiplier: decimal.NewFromInt(1),
		BonusSpent: decimal.Zero, BonusEarned: decimal.Zero,
	}
	if req.table != nil {
		number := req.table.TableNumber
		o.TableID, o.TableNumber = &req.table.ID, &number
	}
	itemsTotal := decimal.Zero
	for i, it := range req.Items {
		m := menu[ids[i]]
		if m == nil {
			return nil, apperr.NotFound("Menu item not found: %s", ids[i])
		}
		if m.CafeID != cafeID {
			return nil, apperr.Conflict("Menu item does not belong to this restaurant: %s", ids[i])
		}
		if !m.Orderable() {
			name := ""
			if m.NameRu != nil {
				name = *m.NameRu
			}
			return nil, apperr.Conflict("Menu item is not available: %s", name)
		}
		if it.Quantity <= 0 {
			return nil, apperr.Conflict("Quantity must be positive for item: %s", ids[i])
		}
		itemsTotal = itemsTotal.Add(m.Price.Mul(decimal.NewFromInt(int64(it.Quantity))))
		id := m.ID
		o.Items = append(o.Items, store.OrderItem{MenuItemID: &id, NameSnapshot: m.SnapshotName(),
			PriceSnapshot: m.Price, Quantity: int32(it.Quantity)})
	}

	if req.OrderType == "delivery" {
		p, err := s.price(ctx, tx, r, &itemsTotal, req.DeliveryLatitude, req.DeliveryLongitude)
		if err != nil {
			return nil, err
		}
		if p.OutOfZone {
			return nil, apperr.Conflict("Адрес вне зоны доставки (%s км)", p.DistanceKm.StringFixed(1))
		}
		o.DeliveryFee, o.SmallOrderFee = *p.Fee, p.SmallOrderFee
		o.CourierFee, o.SurgeMultiplier = p.CourierFee, p.SurgeMultiplier
		if venueCouriersOnly {
			o.CourierFee = &zero // the venue pays its own courier; the platform owes nothing
		}
		o.DeliveryDistanceKm = &p.DistanceKm
		if req.DeliveryLatitude != nil && req.DeliveryLongitude != nil {
			lat, lng := decimal.NewFromFloat(*req.DeliveryLatitude), decimal.NewFromFloat(*req.DeliveryLongitude)
			o.DeliveryLatitude, o.DeliveryLongitude = &lat, &lng
		}
	}
	o.ItemsTotal = itemsTotal
	o.TotalAmount = itemsTotal.Add(o.DeliveryFee).Add(o.SmallOrderFee)
	if o.BonusAccrualPercent, err = s.snapshotAccrualPercent(ctx, tx, cafeID); err != nil {
		return nil, err
	}
	if err := store.InsertOrder(ctx, tx, o); err != nil {
		return nil, err
	}

	// Before payment init: spending bonuses lowers the amount to charge.
	if err := s.redeem(ctx, tx, o, r, req.BonusToSpend); err != nil {
		return nil, err
	}
	if requiresOnlinePayment(o.PaymentMethod) {
		url := stubPaymentURL(o)
		provider := o.PaymentMethod
		o.PaymentURL, o.PaymentProvider = &url, &provider
	}
	if err := store.UpdateOrder(ctx, tx, o); err != nil {
		return nil, err
	}
	return o, nil
}

// stubPaymentURL stands in for Kaspi Pay / Halyk Epay hosted checkout until merchant
// credentials exist; the webhook endpoint simulates the provider's confirmation.
func stubPaymentURL(o *store.Order) string {
	return "https://stub-payments.mazirapp.local/" + o.PaymentMethod + "/" + uuid.NewString() +
		"?orderId=" + o.ID.String() + "&amount=" + o.TotalAmount.StringFixed(2)
}

// ConfirmPayment is where the payment webhook lands; a paid online order becomes visible
// to the kitchen only now.
func (s *Service) ConfirmPayment(ctx context.Context, orderID uuid.UUID, paymentStatus string) (*OrderResponse, error) {
	var order *store.Order
	var becameVisible bool
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		o, err := store.GetOrderForUpdate(ctx, tx, orderID)
		if err != nil {
			return orNotFound(err, "Order not found: %s", orderID)
		}
		wasVisible := visibleToKitchen(o)
		o.PaymentStatus = paymentStatus
		if paymentStatus == "failed" {
			if err := s.refundRedemption(ctx, tx, o); err != nil {
				return err
			}
		}
		if err := store.UpdateOrder(ctx, tx, o); err != nil {
			return err
		}
		order, becameVisible = o, !wasVisible && visibleToKitchen(o)
		return nil
	})
	if err != nil {
		return nil, err
	}
	if becameVisible {
		s.afterKitchenVisible(order)
	}
	return s.toOrderResponse(ctx, s.pool, order)
}

// afterKitchenVisible tells the venue's tablets and pushes the order to iiko (async).
func (s *Service) afterKitchenVisible(o *store.Order) {
	s.broadcast(context.Background(), "new_order", o)
	if o.OrderType == "dine_in" {
		return // iiko sync covers deliveries only (deliveries/create); table orders stay in Lowlight
	}
	id := o.ID
	s.goBackground("iiko-dispatch", func(ctx context.Context) error {
		_, err := s.SyncOrderToIiko(ctx, id)
		return err
	})
}

func (s *Service) UserOrders(ctx context.Context, userID uuid.UUID) ([]OrderResponse, error) {
	orders, err := store.ListOrdersByUser(ctx, s.pool, userID)
	if err != nil {
		return nil, err
	}
	return s.toOrderResponses(ctx, s.pool, orders)
}

func (s *Service) UserOrder(ctx context.Context, userID, orderID uuid.UUID) (*OrderResponse, error) {
	o, err := store.GetOrder(ctx, s.pool, orderID)
	if err != nil {
		return nil, orNotFound(err, "Order not found: %s", orderID)
	}
	if o.UserID != userID {
		return nil, apperr.Forbidden("This order does not belong to you")
	}
	return s.toOrderResponse(ctx, s.pool, o)
}

// --- Staff side ---------------------------------------------------------------------------------

func (s *Service) IncomingOrders(ctx context.Context, ownerID uuid.UUID, status string) ([]OrderResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	orders, err := store.ListOrdersByCafe(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	var filtered []*store.Order
	for _, o := range orders {
		if visibleToKitchen(o) && (strings.TrimSpace(status) == "" || o.Status == status) {
			filtered = append(filtered, o)
		}
	}
	return s.toOrderResponses(ctx, s.pool, filtered)
}

// UpdateOrderStatus is the venue moving an order along; customers never change status.
func (s *Service) UpdateOrderStatus(ctx context.Context, ownerID, orderID uuid.UUID, status string) (*OrderResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	var order *store.Order
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		o, err := store.GetOrderForUpdate(ctx, tx, orderID)
		if err != nil {
			return orNotFound(err, "Order not found: %s", orderID)
		}
		if o.CafeID != r.ID {
			return apperr.Forbidden("This order does not belong to your restaurant")
		}
		if o.OrderType == "dine_in" && status == "delivering" {
			return apperr.Conflict("A table order is served by a waiter: mark it delivered")
		}
		o.Status = status
		if status == "delivering" && o.PickedUpAt == nil {
			now := time.Now()
			o.PickedUpAt = &now
		}
		switch status {
		case "delivered":
			if err := s.markDelivered(ctx, tx, o); err != nil {
				return err
			}
		case "cancelled":
			if err := s.onOrderCancelled(ctx, tx, o); err != nil {
				return err
			}
		}
		order = o
		return store.UpdateOrder(ctx, tx, o)
	})
	if err != nil {
		return nil, err
	}
	s.broadcast(ctx, "order_updated", order)
	return s.toOrderResponse(ctx, s.pool, order)
}

func (s *Service) TodayAnalytics(ctx context.Context, ownerID uuid.UUID) (*AnalyticsResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	orders, err := store.ListOrdersByCafe(ctx, s.pool, r.ID)
	if err != nil {
		return nil, err
	}
	now := time.Now().In(almaty)
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, almaty)
	revenue := decimal.Zero
	count := 0
	for _, o := range orders {
		created := o.CreatedAt.In(almaty)
		sameDay := created.Year() == today.Year() && created.YearDay() == today.YearDay()
		if visibleToKitchen(o) && o.Status != "cancelled" && sameDay {
			revenue = revenue.Add(o.TotalAmount)
			count++
		}
	}
	average := decimal.Zero
	if count > 0 {
		average = revenue.DivRound(decimal.NewFromInt(int64(count)), 2)
	}
	return &AnalyticsResponse{Date: Date{today}, OrderCount: count, Revenue: revenue, AverageCheck: average}, nil
}

// markDelivered is the last step of any order: credits bonuses, stamps the time and, for a
// courier delivery, fixes the platform commission (floor, whole tenge).
func (s *Service) markDelivered(ctx context.Context, q db.DBTX, o *store.Order) error {
	o.Status = "delivered"
	if o.DeliveredAt == nil {
		now := time.Now()
		o.DeliveredAt = &now
	}
	if o.CourierID != nil && o.CourierCommission == nil {
		c := s.courierCommission(courierFee(o))
		o.CourierCommission = &c
	}
	return s.onOrderDelivered(ctx, q, o)
}

// courierFee is what the courier earns before commission; older orders paid from the delivery fee.
func courierFee(o *store.Order) decimal.Decimal {
	if o.CourierFee != nil {
		return *o.CourierFee
	}
	return o.DeliveryFee
}

func (s *Service) courierCommission(fee decimal.Decimal) decimal.Decimal {
	return fee.Mul(decimal.NewFromInt(int64(s.cfg.CourierCommissionPercent))).Div(decimal.NewFromInt(100)).Floor()
}

// broadcast sends {"type", "order"} to the venue's kitchen tablets.
func (s *Service) broadcast(ctx context.Context, kind string, o *store.Order) {
	resp, err := s.toOrderResponse(ctx, s.pool, o)
	if err != nil {
		slog.Warn("Failed to build broadcast", "type", kind, "orderId", o.ID, "err", err)
		return
	}
	payload, err := json.Marshal(map[string]any{"type": kind, "order": resp})
	if err != nil {
		slog.Warn("Failed to broadcast", "type", kind, "orderId", o.ID, "err", err)
		return
	}
	s.hub.Broadcast(o.CafeID, payload)
}

func (s *Service) toOrderResponse(ctx context.Context, q db.DBTX, o *store.Order) (*OrderResponse, error) {
	items := make([]OrderItemResponse, 0, len(o.Items))
	for _, it := range o.Items {
		items = append(items, OrderItemResponse{MenuItemID: idString(it.MenuItemID), Name: it.NameSnapshot,
			Price: it.PriceSnapshot, Quantity: it.Quantity})
	}
	resp := &OrderResponse{
		ID: o.ID.String(), CafeID: o.CafeID.String(), OrderType: o.OrderType, Status: o.Status,
		PaymentMethod: o.PaymentMethod, PaymentStatus: o.PaymentStatus, PaymentURL: o.PaymentURL,
		CustomerName: o.CustomerName, CustomerPhone: o.CustomerPhone, DeliveryAddress: o.DeliveryAddress,
		Notes: o.Notes, ItemsTotal: o.ItemsTotal, DeliveryFee: o.DeliveryFee, SmallOrderFee: o.SmallOrderFee,
		SurgeMultiplier: o.SurgeMultiplier, DeliveryDistanceKm: o.DeliveryDistanceKm, TotalAmount: o.TotalAmount,
		Items: items, CreatedAt: utc(o.CreatedAt), BonusSpent: o.BonusSpent, BonusEarned: o.BonusEarned,
		TableID: idString(o.TableID), TableNumber: o.TableNumber,
		DeliveryByVenue: o.OrderType == "delivery" && o.CourierID == nil && venueCouriersOnly,
	}
	if o.CourierID != nil {
		c, err := store.GetClient(ctx, q, *o.CourierID)
		if err != nil && !errors.Is(err, store.ErrNotFound) {
			return nil, err
		}
		if c != nil {
			resp.CourierName, resp.CourierPhone = c.FullName, c.Phone
		}
	}
	return resp, nil
}

func (s *Service) toOrderResponses(ctx context.Context, q db.DBTX, orders []*store.Order) ([]OrderResponse, error) {
	out := make([]OrderResponse, 0, len(orders))
	for _, o := range orders {
		r, err := s.toOrderResponse(ctx, q, o)
		if err != nil {
			return nil, err
		}
		out = append(out, *r)
	}
	return out, nil
}

// --- Group orders -------------------------------------------------------------------------------

// Group orders: anyone with the link (and any JWT, even a guest one) adds dishes under a
// display name; only the host completes it, through the same server-priced order path.

func (s *Service) CreateGroupOrder(ctx context.Context, userID uuid.UUID, cafeID string) (*GroupOrderResponse, error) {
	id, err := parseID("cafeId", cafeID)
	if err != nil {
		return nil, err
	}
	if _, err := store.GetRestaurant(ctx, s.pool, id); err != nil {
		return nil, orNotFound(err, "Restaurant not found: %s", id)
	}
	g := &store.GroupOrder{CafeID: id, HostUserID: userID}
	if err := store.InsertGroupOrder(ctx, s.pool, g); err != nil {
		return nil, err
	}
	return s.toGroupOrder(ctx, s.pool, g)
}

func (s *Service) activeGroupOrder(ctx context.Context, q db.DBTX, id uuid.UUID) (*store.GroupOrder, error) {
	g, err := store.GetGroupOrder(ctx, q, id)
	if err != nil {
		return nil, orNotFound(err, "Group order not found: %s", id)
	}
	if g.Status != "active" {
		return nil, apperr.Conflict("This group order is no longer active")
	}
	return g, nil
}

func (s *Service) GroupOrder(ctx context.Context, id uuid.UUID) (*GroupOrderResponse, error) {
	g, err := s.activeGroupOrder(ctx, s.pool, id)
	if err != nil {
		return nil, err
	}
	return s.toGroupOrder(ctx, s.pool, g)
}

type UpsertGroupOrderItemRequest struct {
	MenuItemID string `json:"menuItemId"`
	UserName   string `json:"userName"`
	Quantity   int    `json:"quantity"`
}

func (s *Service) UpsertGroupOrderItem(ctx context.Context, groupID, userID uuid.UUID, req UpsertGroupOrderItemRequest) (*GroupOrderResponse, error) {
	g, err := s.activeGroupOrder(ctx, s.pool, groupID)
	if err != nil {
		return nil, err
	}
	menuItemID, err := parseID("menuItemId", req.MenuItemID)
	if err != nil {
		return nil, err
	}
	m, err := store.GetMenuItem(ctx, s.pool, menuItemID)
	if err != nil {
		return nil, orNotFound(err, "Menu item not found: %s", menuItemID)
	}
	if m.CafeID != g.CafeID {
		return nil, apperr.Conflict("Menu item does not belong to this group order's restaurant")
	}
	if !m.Orderable() {
		return nil, apperr.Conflict("Menu item is not available")
	}
	if req.Quantity <= 0 {
		err = store.DeleteGroupOrderItem(ctx, s.pool, groupID, userID, menuItemID)
	} else {
		err = store.UpsertGroupOrderItem(ctx, s.pool, groupID, userID, menuItemID, req.UserName, int32(req.Quantity))
	}
	if err != nil {
		return nil, err
	}
	return s.toGroupOrder(ctx, s.pool, g)
}

type CompleteGroupOrderRequest struct {
	OrderType       string  `json:"orderType"`
	PaymentMethod   string  `json:"paymentMethod"`
	CustomerName    string  `json:"customerName"`
	CustomerPhone   string  `json:"customerPhone"`
	DeliveryAddress *string `json:"deliveryAddress"`
	Notes           *string `json:"notes"`
}

func (s *Service) CompleteGroupOrder(ctx context.Context, userID, groupID uuid.UUID, req CompleteGroupOrderRequest) (*OrderResponse, error) {
	var order *store.Order
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		g, err := s.activeGroupOrder(ctx, tx, groupID)
		if err != nil {
			return err
		}
		if g.HostUserID != userID {
			return apperr.Forbidden("Only the host who created this group order can complete it")
		}
		items, err := store.ListGroupOrderItems(ctx, tx, groupID)
		if err != nil {
			return err
		}
		if len(items) == 0 {
			return apperr.Conflict("Group order has no items yet")
		}
		orderItems := make([]OrderItemRequest, 0, len(items))
		for _, it := range items {
			orderItems = append(orderItems, OrderItemRequest{MenuItemID: it.MenuItemID.String(), Quantity: int(it.Quantity)})
		}
		// Group orders spend no bonuses (the host still earns them) and have no map point.
		order, err = s.createOrder(ctx, tx, userID, CreateOrderRequest{
			CafeID: g.CafeID.String(), OrderType: req.OrderType, PaymentMethod: req.PaymentMethod,
			CustomerName: req.CustomerName, CustomerPhone: req.CustomerPhone,
			DeliveryAddress: req.DeliveryAddress, Notes: req.Notes, Items: orderItems,
		})
		if err != nil {
			return err
		}
		return store.SetGroupOrderStatus(ctx, tx, groupID, "completed")
	})
	if err != nil {
		return nil, err
	}
	if visibleToKitchen(order) {
		s.afterKitchenVisible(order)
	}
	return s.toOrderResponse(ctx, s.pool, order)
}

func (s *Service) toGroupOrder(ctx context.Context, q db.DBTX, g *store.GroupOrder) (*GroupOrderResponse, error) {
	items, err := store.ListGroupOrderItems(ctx, q, g.ID)
	if err != nil {
		return nil, err
	}
	ids := make([]uuid.UUID, 0, len(items))
	for _, it := range items {
		ids = append(ids, it.MenuItemID)
	}
	menu, err := store.MenuItemsByID(ctx, q, ids)
	if err != nil {
		return nil, err
	}
	total := decimal.Zero
	out := make([]GroupOrderItem, 0, len(items))
	for _, it := range items {
		price, name := decimal.Zero, "?"
		if m := menu[it.MenuItemID]; m != nil {
			price, name = m.Price, m.SnapshotName()
		}
		total = total.Add(price.Mul(decimal.NewFromInt(int64(it.Quantity))))
		out = append(out, GroupOrderItem{ID: it.ID.String(), UserID: it.UserID.String(), UserName: it.UserName,
			MenuItemID: it.MenuItemID.String(), MenuItemName: name, Price: price, Quantity: it.Quantity})
	}
	return &GroupOrderResponse{ID: g.ID.String(), CafeID: g.CafeID.String(), HostUserID: g.HostUserID.String(),
		Status: g.Status, Items: out, Total: total}, nil
}
