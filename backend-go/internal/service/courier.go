package service

import (
	"context"
	"sort"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/store"
)

// Courier flow: a venue accepts a delivery order → it shows up in AvailableOrders for
// couriers on shift → one courier takes it (AcceptOrder, atomic) → picks it up (status
// delivering) → hands it over (delivered). The courier earns the delivery fee minus the
// platform commission.

const maxActiveOrders = 3 // a courier may carry this many orders at once

func finished(status string) bool { return status == "delivered" || status == "cancelled" }

func startOfDay(t time.Time) time.Time {
	t = t.In(almaty)
	return time.Date(t.Year(), t.Month(), t.Day(), 0, 0, 0, 0, almaty)
}

func (s *Service) CourierMe(ctx context.Context, courierID uuid.UUID) (*CourierMeResponse, error) {
	c, err := store.GetClient(ctx, s.pool, courierID)
	if err != nil {
		return nil, orNotFound(err, "Courier not found")
	}
	profile, err := store.GetOrCreateCourierProfile(ctx, s.pool, courierID)
	if err != nil {
		return nil, err
	}
	now := time.Now()
	today, err := s.deliveredBetween(ctx, courierID, startOfDay(now), now)
	if err != nil {
		return nil, err
	}
	earnings := decimal.Zero
	for _, o := range today {
		earnings = earnings.Add(s.payout(o))
	}
	return &CourierMeResponse{ID: c.ID.String(), FullName: c.FullName, Phone: c.Phone, Email: c.Email,
		OnShift: profile.OnShift, CommissionPercent: s.cfg.CourierCommissionPercent,
		TodayDeliveries: len(today), TodayEarnings: earnings}, nil
}

func (s *Service) SetShift(ctx context.Context, courierID uuid.UUID, onShift bool) (*CourierMeResponse, error) {
	if _, err := store.GetOrCreateCourierProfile(ctx, s.pool, courierID); err != nil {
		return nil, err
	}
	if err := store.SetCourierShift(ctx, s.pool, courierID, onShift); err != nil {
		return nil, err
	}
	return s.CourierMe(ctx, courierID)
}

func (s *Service) UpdateCourierLocation(ctx context.Context, courierID uuid.UUID, lat, lng decimal.Decimal) error {
	if _, err := store.GetOrCreateCourierProfile(ctx, s.pool, courierID); err != nil {
		return err
	}
	return store.SetCourierLocation(ctx, s.pool, courierID, lat, lng, time.Now())
}

// AvailableOrders: open delivery orders from the last 6 hours; empty while off shift.
func (s *Service) AvailableOrders(ctx context.Context, courierID uuid.UUID) ([]CourierOrderResponse, error) {
	profile, err := store.GetOrCreateCourierProfile(ctx, s.pool, courierID)
	if err != nil {
		return nil, err
	}
	if !profile.OnShift || venueCouriersOnly {
		return []CourierOrderResponse{}, nil // venue couriers only: nothing for platform couriers
	}
	orders, err := store.ListUnassignedDeliveries(ctx, s.pool, time.Now().Add(-6*time.Hour))
	if err != nil {
		return nil, err
	}
	var visible []*store.Order
	for _, o := range orders {
		if visibleToKitchen(o) {
			visible = append(visible, o)
		}
	}
	return s.toCourierOrders(ctx, visible)
}

// ActiveOrders: taken by the courier and not finished yet.
func (s *Service) ActiveOrders(ctx context.Context, courierID uuid.UUID) ([]CourierOrderResponse, error) {
	orders, err := s.activeOrders(ctx, s.pool, courierID)
	if err != nil {
		return nil, err
	}
	return s.toCourierOrders(ctx, orders)
}

func (s *Service) AcceptOrder(ctx context.Context, courierID, orderID uuid.UUID) (*CourierOrderResponse, error) {
	profile, err := store.GetOrCreateCourierProfile(ctx, s.pool, courierID)
	if err != nil {
		return nil, err
	}
	if venueCouriersOnly {
		return nil, apperr.Conflict("Сейчас заказы доставляют курьеры заведений")
	}
	if !profile.OnShift {
		return nil, apperr.BadRequest("Начните смену, чтобы брать заказы")
	}
	var order *store.Order
	repeated := false
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		existing, err := store.GetOrder(ctx, tx, orderID)
		if err != nil {
			return orNotFound(err, "Order not found: %s", orderID)
		}
		if existing.CourierID != nil && *existing.CourierID == courierID {
			order, repeated = existing, true // a repeated tap on "accept" is not an error
			return nil
		}
		active, err := s.activeOrders(ctx, tx, courierID)
		if err != nil {
			return err
		}
		if len(active) >= maxActiveOrders {
			return apperr.Conflict("Можно везти не больше %d заказов одновременно", maxActiveOrders)
		}
		ok, err := store.AssignCourier(ctx, tx, orderID, courierID, time.Now())
		if err != nil {
			return err
		}
		if !ok {
			return apperr.Conflict("Заказ уже взял другой курьер")
		}
		order, err = store.GetOrder(ctx, tx, orderID)
		return err
	})
	if err != nil {
		return nil, err
	}
	if !repeated {
		s.broadcast(ctx, "order_updated", order)
	}
	return s.toCourierOrder(ctx, order)
}

// courierOrderTx loads the courier's own order under a row lock and applies fn.
func (s *Service) courierOrderTx(ctx context.Context, courierID, orderID uuid.UUID, fn func(tx pgx.Tx, o *store.Order) error) (*store.Order, error) {
	var order *store.Order
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		o, err := store.GetOrderForUpdate(ctx, tx, orderID)
		if err != nil {
			return orNotFound(err, "Order not found: %s", orderID)
		}
		if o.CourierID == nil || *o.CourierID != courierID {
			return apperr.Forbidden("Это не ваш заказ")
		}
		if err := fn(tx, o); err != nil {
			return err
		}
		order = o
		return store.UpdateOrder(ctx, tx, o)
	})
	if err != nil {
		return nil, err
	}
	s.broadcast(ctx, "order_updated", order)
	return order, nil
}

func (s *Service) PickUpOrder(ctx context.Context, courierID, orderID uuid.UUID) (*CourierOrderResponse, error) {
	o, err := s.courierOrderTx(ctx, courierID, orderID, func(_ pgx.Tx, o *store.Order) error {
		switch o.Status {
		case "ready", "delivering":
		case "cancelled":
			return apperr.Conflict("Заведение отменило заказ")
		default:
			return apperr.Conflict("Заказ ещё готовится — дождитесь, пока заведение отметит его готовым")
		}
		o.Status = "delivering"
		if o.PickedUpAt == nil {
			now := time.Now()
			o.PickedUpAt = &now
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.toCourierOrder(ctx, o)
}

func (s *Service) DeliverOrder(ctx context.Context, courierID, orderID uuid.UUID) (*CourierOrderResponse, error) {
	o, err := s.courierOrderTx(ctx, courierID, orderID, func(tx pgx.Tx, o *store.Order) error {
		if o.Status != "delivering" {
			return apperr.Conflict("Сначала заберите заказ в заведении")
		}
		return s.markDelivered(ctx, tx, o)
	})
	if err != nil {
		return nil, err
	}
	return s.toCourierOrder(ctx, o)
}

// ReleaseOrder gives an order back before pickup (e.g. a flat tyre).
func (s *Service) ReleaseOrder(ctx context.Context, courierID, orderID uuid.UUID) error {
	_, err := s.courierOrderTx(ctx, courierID, orderID, func(_ pgx.Tx, o *store.Order) error {
		if o.PickedUpAt != nil || finished(o.Status) {
			return apperr.Conflict("Заказ уже забран — отказаться нельзя")
		}
		o.CourierID, o.CourierAssignedAt = nil, nil
		return nil
	})
	return err
}

func (s *Service) CourierEarnings(ctx context.Context, courierID uuid.UUID, period string) (*CourierEarningsResponse, error) {
	now := time.Now()
	today := startOfDay(now)
	var from time.Time
	switch period {
	case "", "today":
		period, from = "today", today
	case "week":
		from = today.AddDate(0, 0, -6)
	case "month":
		from = today.AddDate(0, 0, -29)
	default:
		return nil, apperr.BadRequest("period must be today, week or month")
	}
	orders, err := s.deliveredBetween(ctx, courierID, from, now)
	if err != nil {
		return nil, err
	}
	fees, commission := decimal.Zero, decimal.Zero
	for _, o := range orders {
		fees = fees.Add(courierFee(o))
		commission = commission.Add(s.commission(o))
	}
	list, err := s.toCourierOrders(ctx, orders)
	if err != nil {
		return nil, err
	}
	return &CourierEarningsResponse{Period: period, Deliveries: len(orders), DeliveryFees: fees,
		Commission: commission, Payout: fees.Sub(commission), Orders: list}, nil
}

// --- Helpers ------------------------------------------------------------------------------------

func (s *Service) activeOrders(ctx context.Context, q db.DBTX, courierID uuid.UUID) ([]*store.Order, error) {
	orders, err := store.ListOrdersByCourier(ctx, q, courierID)
	if err != nil {
		return nil, err
	}
	var out []*store.Order
	for _, o := range orders {
		if !finished(o.Status) {
			out = append(out, o)
		}
	}
	return out, nil
}

func (s *Service) deliveredBetween(ctx context.Context, courierID uuid.UUID, from, to time.Time) ([]*store.Order, error) {
	orders, err := store.ListOrdersByCourier(ctx, s.pool, courierID)
	if err != nil {
		return nil, err
	}
	var out []*store.Order
	for _, o := range orders {
		if o.Status == "delivered" && o.DeliveredAt != nil && !o.DeliveredAt.Before(from) && !o.DeliveredAt.After(to) {
			out = append(out, o)
		}
	}
	sort.SliceStable(out, func(i, j int) bool { return out[i].DeliveredAt.After(*out[j].DeliveredAt) })
	return out, nil
}

// commission is fixed at delivery; before that, what it will be at the current rate.
func (s *Service) commission(o *store.Order) decimal.Decimal {
	if o.CourierCommission != nil {
		return *o.CourierCommission
	}
	return s.courierCommission(courierFee(o))
}

func (s *Service) payout(o *store.Order) decimal.Decimal { return courierFee(o).Sub(s.commission(o)) }

func (s *Service) toCourierOrders(ctx context.Context, orders []*store.Order) ([]CourierOrderResponse, error) {
	seen := map[uuid.UUID]bool{}
	var ids []uuid.UUID
	for _, o := range orders {
		if !seen[o.CafeID] {
			seen[o.CafeID] = true
			ids = append(ids, o.CafeID)
		}
	}
	rs, err := store.ListRestaurantsByIDs(ctx, s.pool, ids)
	if err != nil {
		return nil, err
	}
	venues := map[uuid.UUID]*store.Restaurant{}
	for _, r := range rs {
		venues[r.ID] = r
	}
	out := make([]CourierOrderResponse, 0, len(orders))
	for _, o := range orders {
		out = append(out, s.courierOrderResponse(o, venues[o.CafeID]))
	}
	return out, nil
}

func (s *Service) toCourierOrder(ctx context.Context, o *store.Order) (*CourierOrderResponse, error) {
	list, err := s.toCourierOrders(ctx, []*store.Order{o})
	if err != nil {
		return nil, err
	}
	return &list[0], nil
}

func (s *Service) courierOrderResponse(o *store.Order, venue *store.Restaurant) CourierOrderResponse {
	items := make([]CourierOrderItem, 0, len(o.Items))
	for _, it := range o.Items {
		items = append(items, CourierOrderItem{Name: it.NameSnapshot, Quantity: it.Quantity})
	}
	cash := o.TotalAmount
	if requiresOnlinePayment(o.PaymentMethod) {
		cash = decimal.Zero
	}
	resp := CourierOrderResponse{
		ID: o.ID.String(), Status: o.Status, CustomerName: o.CustomerName, CustomerPhone: o.CustomerPhone,
		DeliveryAddress: o.DeliveryAddress, Notes: o.Notes, Items: items, TotalAmount: o.TotalAmount,
		PaymentMethod: o.PaymentMethod, CashToCollect: cash, DeliveryFee: courierFee(o), Commission: s.commission(o),
		Payout: s.payout(o), CreatedAt: utc(o.CreatedAt), AssignedAt: utcPtr(o.CourierAssignedAt),
		PickedUpAt: utcPtr(o.PickedUpAt), DeliveredAt: utcPtr(o.DeliveredAt),
	}
	if venue != nil {
		name := venue.NameRu
		if name == nil {
			name = venue.NameEn
		}
		resp.Venue = &CourierVenue{ID: venue.ID.String(), Name: name, Address: venue.Address, Phone: venue.Phone,
			Latitude: venue.Latitude, Longitude: venue.Longitude}
	}
	return resp
}
