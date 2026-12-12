package store

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"lowlight/backend/internal/db"
)

const orderCols = `id, cafe_id, user_id, order_type, status, payment_method, payment_status, payment_url,
	payment_provider, customer_name, customer_phone, delivery_address, notes, items_total, delivery_fee,
	total_amount, bonus_spent, bonus_earned, bonus_accrual_percent, iiko_order_id, iiko_correlation_id,
	iiko_status, iiko_error_message, courier_id, courier_assigned_at, picked_up_at, delivered_at,
	courier_commission, delivery_latitude, delivery_longitude, delivery_distance_km, small_order_fee,
	surge_multiplier, courier_fee, table_id, table_number, created_at, updated_at`

func scanOrder(row pgx.Row) (*Order, error) {
	var o Order
	err := row.Scan(&o.ID, &o.CafeID, &o.UserID, &o.OrderType, &o.Status, &o.PaymentMethod, &o.PaymentStatus,
		&o.PaymentURL, &o.PaymentProvider, &o.CustomerName, &o.CustomerPhone, &o.DeliveryAddress, &o.Notes,
		&o.ItemsTotal, &o.DeliveryFee, &o.TotalAmount, &o.BonusSpent, &o.BonusEarned, &o.BonusAccrualPercent,
		&o.IikoOrderID, &o.IikoCorrelationID, &o.IikoStatus, &o.IikoErrorMessage, &o.CourierID,
		&o.CourierAssignedAt, &o.PickedUpAt, &o.DeliveredAt, &o.CourierCommission, &o.DeliveryLatitude,
		&o.DeliveryLongitude, &o.DeliveryDistanceKm, &o.SmallOrderFee, &o.SurgeMultiplier, &o.CourierFee,
		&o.TableID, &o.TableNumber, &o.CreatedAt, &o.UpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	o.Items = []OrderItem{}
	return &o, nil
}

// queryOrders loads orders and their lines (two queries).
func queryOrders(ctx context.Context, q db.DBTX, sql string, args ...any) ([]*Order, error) {
	rows, err := q.Query(ctx, sql, args...)
	if err != nil {
		return nil, err
	}
	var orders []*Order
	for rows.Next() {
		o, err := scanOrder(rows)
		if err != nil {
			rows.Close()
			return nil, err
		}
		orders = append(orders, o)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if err := attachItems(ctx, q, orders); err != nil {
		return nil, err
	}
	return orders, nil
}

func attachItems(ctx context.Context, q db.DBTX, orders []*Order) error {
	if len(orders) == 0 {
		return nil
	}
	byID := make(map[uuid.UUID]*Order, len(orders))
	ids := make([]uuid.UUID, 0, len(orders))
	for _, o := range orders {
		byID[o.ID] = o
		ids = append(ids, o.ID)
	}
	rows, err := q.Query(ctx, `select id, order_id, menu_item_id, name_snapshot, price_snapshot, quantity
		from order_items where order_id = any($1) order by ctid`, ids)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var it OrderItem
		if err := rows.Scan(&it.ID, &it.OrderID, &it.MenuItemID, &it.NameSnapshot, &it.PriceSnapshot, &it.Quantity); err != nil {
			return err
		}
		byID[it.OrderID].Items = append(byID[it.OrderID].Items, it)
	}
	return rows.Err()
}

func GetOrder(ctx context.Context, q db.DBTX, id uuid.UUID) (*Order, error) {
	orders, err := queryOrders(ctx, q, `select `+orderCols+` from orders where id = $1`, id)
	if err != nil {
		return nil, err
	}
	if len(orders) == 0 {
		return nil, ErrNotFound
	}
	return orders[0], nil
}

// GetOrderForUpdate row-locks the order for a status change.
func GetOrderForUpdate(ctx context.Context, q db.DBTX, id uuid.UUID) (*Order, error) {
	orders, err := queryOrders(ctx, q, `select `+orderCols+` from orders where id = $1 for update`, id)
	if err != nil {
		return nil, err
	}
	if len(orders) == 0 {
		return nil, ErrNotFound
	}
	return orders[0], nil
}

func ListOrdersByUser(ctx context.Context, q db.DBTX, userID uuid.UUID) ([]*Order, error) {
	return queryOrders(ctx, q, `select `+orderCols+` from orders where user_id = $1 order by created_at desc`, userID)
}

func ListOrdersByCafe(ctx context.Context, q db.DBTX, cafeID uuid.UUID) ([]*Order, error) {
	return queryOrders(ctx, q, `select `+orderCols+` from orders where cafe_id = $1 order by created_at desc`, cafeID)
}

func ListOrdersByCourier(ctx context.Context, q db.DBTX, courierID uuid.UUID) ([]*Order, error) {
	return queryOrders(ctx, q, `select `+orderCols+` from orders where courier_id = $1 order by created_at desc`, courierID)
}

// ListUnassignedDeliveries: delivery orders nobody has taken yet that the venue is already working on.
func ListUnassignedDeliveries(ctx context.Context, q db.DBTX, since time.Time) ([]*Order, error) {
	return queryOrders(ctx, q, `select `+orderCols+` from orders
		where order_type = 'delivery' and courier_id is null and status in ('confirmed', 'preparing', 'ready')
		  and created_at > $1
		order by created_at asc`, since)
}

// CountWaitingForCourier is the demand side of surge pricing.
func CountWaitingForCourier(ctx context.Context, q db.DBTX, since time.Time) (int64, error) {
	var n int64
	err := q.QueryRow(ctx, `select count(*) from orders
		where order_type = 'delivery' and courier_id is null
		  and status in ('pending', 'confirmed', 'preparing', 'ready') and created_at > $1`, since).Scan(&n)
	return n, err
}

// AssignCourier is the atomic take: exactly one courier wins even if several tap "accept" at once.
func AssignCourier(ctx context.Context, q db.DBTX, orderID, courierID uuid.UUID, now time.Time) (bool, error) {
	tag, err := q.Exec(ctx, `update orders set courier_id = $2, courier_assigned_at = $3, updated_at = $3
		where id = $1 and courier_id is null and order_type = 'delivery'
		  and status in ('confirmed', 'preparing', 'ready')`, orderID, courierID, now)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() == 1, nil
}

// InsertOrder stores the order and its lines, filling in ids and timestamps.
func InsertOrder(ctx context.Context, q db.DBTX, o *Order) error {
	if o.Status == "" {
		o.Status = "pending"
	}
	if o.PaymentStatus == "" {
		o.PaymentStatus = "pending"
	}
	if o.IikoStatus == "" {
		o.IikoStatus = "NONE"
	}
	err := q.QueryRow(ctx, `
		insert into orders (cafe_id, user_id, order_type, status, payment_method, payment_status, payment_url,
			payment_provider, customer_name, customer_phone, delivery_address, notes, items_total, delivery_fee,
			total_amount, bonus_spent, bonus_earned, bonus_accrual_percent, iiko_status, delivery_latitude,
			delivery_longitude, delivery_distance_km, small_order_fee, surge_multiplier, courier_fee, table_id,
			table_number)
		values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22,
			$23, $24, $25, $26, $27)
		returning id, created_at, updated_at`,
		o.CafeID, o.UserID, o.OrderType, o.Status, o.PaymentMethod, o.PaymentStatus, o.PaymentURL, o.PaymentProvider,
		o.CustomerName, o.CustomerPhone, o.DeliveryAddress, o.Notes, o.ItemsTotal, o.DeliveryFee, o.TotalAmount,
		o.BonusSpent, o.BonusEarned, o.BonusAccrualPercent, o.IikoStatus, o.DeliveryLatitude, o.DeliveryLongitude,
		o.DeliveryDistanceKm, o.SmallOrderFee, o.SurgeMultiplier, o.CourierFee, o.TableID, o.TableNumber,
	).Scan(&o.ID, &o.CreatedAt, &o.UpdatedAt)
	if err != nil {
		return err
	}
	for i := range o.Items {
		it := &o.Items[i]
		it.OrderID = o.ID
		if err := q.QueryRow(ctx, `insert into order_items (order_id, menu_item_id, name_snapshot, price_snapshot, quantity)
			values ($1, $2, $3, $4, $5) returning id`,
			it.OrderID, it.MenuItemID, it.NameSnapshot, it.PriceSnapshot, it.Quantity).Scan(&it.ID); err != nil {
			return err
		}
	}
	return nil
}

// UpdateOrder writes back every mutable column (lines never change after creation).
func UpdateOrder(ctx context.Context, q db.DBTX, o *Order) error {
	o.UpdatedAt = time.Now()
	_, err := q.Exec(ctx, `
		update orders set status = $2, payment_status = $3, payment_url = $4, payment_provider = $5,
			total_amount = $6, bonus_spent = $7, bonus_earned = $8, iiko_order_id = $9, iiko_correlation_id = $10,
			iiko_status = $11, iiko_error_message = $12, courier_id = $13, courier_assigned_at = $14,
			picked_up_at = $15, delivered_at = $16, courier_commission = $17, updated_at = $18
		where id = $1`,
		o.ID, o.Status, o.PaymentStatus, o.PaymentURL, o.PaymentProvider, o.TotalAmount, o.BonusSpent, o.BonusEarned,
		o.IikoOrderID, o.IikoCorrelationID, o.IikoStatus, o.IikoErrorMessage, o.CourierID, o.CourierAssignedAt,
		o.PickedUpAt, o.DeliveredAt, o.CourierCommission, o.UpdatedAt)
	return err
}
