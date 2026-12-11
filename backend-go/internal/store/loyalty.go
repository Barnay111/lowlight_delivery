package store

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/db"
)

func GetLoyaltyProgram(ctx context.Context, q db.DBTX, restaurantID uuid.UUID) (*LoyaltyProgram, error) {
	var p LoyaltyProgram
	err := q.QueryRow(ctx, `select restaurant_id, enabled, accrual_percent, max_redeem_percent, inactivity_expiry_days,
		rules_updated_at from loyalty_programs where restaurant_id = $1`, restaurantID).
		Scan(&p.RestaurantID, &p.Enabled, &p.AccrualPercent, &p.MaxRedeemPercent, &p.InactivityExpiryDays, &p.RulesUpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &p, nil
}

func LoyaltyProgramsByRestaurant(ctx context.Context, q db.DBTX, ids []uuid.UUID) (map[uuid.UUID]*LoyaltyProgram, error) {
	out := map[uuid.UUID]*LoyaltyProgram{}
	if len(ids) == 0 {
		return out, nil
	}
	rows, err := q.Query(ctx, `select restaurant_id, enabled, accrual_percent, max_redeem_percent, inactivity_expiry_days,
		rules_updated_at from loyalty_programs where restaurant_id = any($1)`, ids)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var p LoyaltyProgram
		if err := rows.Scan(&p.RestaurantID, &p.Enabled, &p.AccrualPercent, &p.MaxRedeemPercent,
			&p.InactivityExpiryDays, &p.RulesUpdatedAt); err != nil {
			return nil, err
		}
		out[p.RestaurantID] = &p
	}
	return out, rows.Err()
}

func UpsertLoyaltyProgram(ctx context.Context, q db.DBTX, p *LoyaltyProgram) error {
	_, err := q.Exec(ctx, `
		insert into loyalty_programs (restaurant_id, enabled, accrual_percent, max_redeem_percent, inactivity_expiry_days,
			rules_updated_at)
		values ($1, $2, $3, $4, $5, $6)
		on conflict (restaurant_id) do update set enabled = excluded.enabled, accrual_percent = excluded.accrual_percent,
			max_redeem_percent = excluded.max_redeem_percent, inactivity_expiry_days = excluded.inactivity_expiry_days,
			rules_updated_at = excluded.rules_updated_at, updated_at = now()`,
		p.RestaurantID, p.Enabled, p.AccrualPercent, p.MaxRedeemPercent, p.InactivityExpiryDays, p.RulesUpdatedAt)
	return err
}

const accountCols = `id, client_id, restaurant_id, balance, lifetime_earned, last_activity_at`

func ListLoyaltyAccounts(ctx context.Context, q db.DBTX, clientID uuid.UUID) ([]*LoyaltyAccount, error) {
	rows, err := q.Query(ctx, `select `+accountCols+` from loyalty_accounts where client_id = $1 order by created_at`, clientID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []*LoyaltyAccount
	for rows.Next() {
		var a LoyaltyAccount
		if err := rows.Scan(&a.ID, &a.ClientID, &a.RestaurantID, &a.Balance, &a.LifetimeEarned, &a.LastActivityAt); err != nil {
			return nil, err
		}
		out = append(out, &a)
	}
	return out, rows.Err()
}

// LockLoyaltyAccount row-locks a balance so two parallel orders cannot both spend it.
func LockLoyaltyAccount(ctx context.Context, q db.DBTX, clientID, restaurantID uuid.UUID) (*LoyaltyAccount, error) {
	var a LoyaltyAccount
	err := q.QueryRow(ctx, `select `+accountCols+` from loyalty_accounts
		where client_id = $1 and restaurant_id = $2 for update`, clientID, restaurantID).
		Scan(&a.ID, &a.ClientID, &a.RestaurantID, &a.Balance, &a.LifetimeEarned, &a.LastActivityAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &a, nil
}

// InsertLoyaltyAccountIfMissing is race-free: the unique key turns the loser into a no-op.
func InsertLoyaltyAccountIfMissing(ctx context.Context, q db.DBTX, clientID, restaurantID uuid.UUID) error {
	_, err := q.Exec(ctx, `insert into loyalty_accounts (client_id, restaurant_id) values ($1, $2)
		on conflict (client_id, restaurant_id) do nothing`, clientID, restaurantID)
	return err
}

func UpdateLoyaltyAccount(ctx context.Context, q db.DBTX, a *LoyaltyAccount) error {
	_, err := q.Exec(ctx, `update loyalty_accounts set balance = $2, lifetime_earned = $3, last_activity_at = $4,
		updated_at = now() where id = $1`, a.ID, a.Balance, a.LifetimeEarned, a.LastActivityAt)
	return err
}

func GetLoyaltyTransaction(ctx context.Context, q db.DBTX, orderID uuid.UUID, txType string) (*LoyaltyTransaction, error) {
	var t LoyaltyTransaction
	err := q.QueryRow(ctx, `select id, account_id, order_id, type, amount from loyalty_transactions
		where order_id = $1 and type = $2`, orderID, txType).Scan(&t.ID, &t.AccountID, &t.OrderID, &t.Type, &t.Amount)
	if err != nil {
		return nil, notFound(err)
	}
	return &t, nil
}

func InsertLoyaltyTransaction(ctx context.Context, q db.DBTX, accountID uuid.UUID, orderID *uuid.UUID, txType string, amount decimal.Decimal) error {
	_, err := q.Exec(ctx, `insert into loyalty_transactions (account_id, order_id, type, amount) values ($1, $2, $3, $4)`,
		accountID, orderID, txType, amount)
	return err
}

// --- Courier profiles ---------------------------------------------------------------------

// GetOrCreateCourierProfile returns the courier's shift state, creating it on first use.
func GetOrCreateCourierProfile(ctx context.Context, q db.DBTX, clientID uuid.UUID) (*CourierProfile, error) {
	if _, err := q.Exec(ctx, `insert into courier_profiles (client_id) values ($1) on conflict do nothing`, clientID); err != nil {
		return nil, err
	}
	var p CourierProfile
	err := q.QueryRow(ctx, `select client_id, on_shift, latitude, longitude, location_updated_at
		from courier_profiles where client_id = $1`, clientID).
		Scan(&p.ClientID, &p.OnShift, &p.Latitude, &p.Longitude, &p.LocationUpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &p, nil
}

func SetCourierShift(ctx context.Context, q db.DBTX, clientID uuid.UUID, onShift bool) error {
	_, err := q.Exec(ctx, `update courier_profiles set on_shift = $2, updated_at = now() where client_id = $1`, clientID, onShift)
	return err
}

func SetCourierLocation(ctx context.Context, q db.DBTX, clientID uuid.UUID, lat, lng decimal.Decimal, at time.Time) error {
	_, err := q.Exec(ctx, `update courier_profiles set latitude = $2, longitude = $3, location_updated_at = $4,
		updated_at = now() where client_id = $1`, clientID, lat, lng, at)
	return err
}

func CountCouriersOnShift(ctx context.Context, q db.DBTX) (int64, error) {
	var n int64
	err := q.QueryRow(ctx, `select count(*) from courier_profiles where on_shift`).Scan(&n)
	return n, err
}
