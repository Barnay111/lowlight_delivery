package service

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/shopspring/decimal"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/store"
)

// Per-venue bonus engine. Each venue configures and funds its own program; bonuses earned
// at a venue are spent only there.
//
//	create         → snapshotAccrualPercent fixes the rate, redeem debits the bonuses spent
//	payment failed → refundRedemption returns them
//	delivered      → onOrderDelivered credits bonuses on what the client paid for food
//	cancelled      → onOrderCancelled returns spent bonuses and takes back earned ones
//
// Every step is idempotent (one ledger row per order and type). Bonuses are whole tenge,
// always rounded down.

var hundred = decimal.NewFromInt(100)

func wholeTenge(v *decimal.Decimal) decimal.Decimal {
	if v == nil {
		return decimal.Zero
	}
	return v.Floor()
}

func (s *Service) snapshotAccrualPercent(ctx context.Context, q db.DBTX, restaurantID uuid.UUID) (*decimal.Decimal, error) {
	p, err := store.GetLoyaltyProgram(ctx, q, restaurantID)
	if errors.Is(err, store.ErrNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	if !p.Enabled {
		return nil, nil
	}
	return &p.AccrualPercent, nil
}

// redeem spends up to requested bonuses on a just-saved order and lowers its total. Works
// while the program is switched off too: earned balances stay spendable.
func (s *Service) redeem(ctx context.Context, q db.DBTX, o *store.Order, r *store.Restaurant, requested *decimal.Decimal) error {
	amount := wholeTenge(requested)
	if amount.Sign() <= 0 {
		return nil
	}
	if r.IikoEnabled {
		// The iiko payload would show full item prices against a smaller payment.
		return apperr.Conflict("Bonuses cannot be used at this venue yet")
	}
	program, err := store.GetLoyaltyProgram(ctx, q, o.CafeID)
	if errors.Is(err, store.ErrNotFound) {
		return apperr.Conflict("This venue has no bonus program")
	}
	if err != nil {
		return err
	}
	account, err := store.LockLoyaltyAccount(ctx, q, o.UserID, o.CafeID)
	if errors.Is(err, store.ErrNotFound) {
		return apperr.Conflict("Not enough bonuses")
	}
	if err != nil {
		return err
	}
	if err := s.expireIfStale(ctx, q, account, program, time.Now()); err != nil {
		return err
	}
	limitRaw := o.ItemsTotal.Mul(program.MaxRedeemPercent).Div(hundred)
	limit := wholeTenge(&limitRaw)
	if amount.GreaterThan(limit) {
		return apperr.Conflict("At most %s bonuses can be used on this order", limit.String())
	}
	if amount.GreaterThan(account.Balance) {
		return apperr.Conflict("Not enough bonuses")
	}
	account.Balance = account.Balance.Sub(amount)
	account.LastActivityAt = time.Now()
	if err := store.UpdateLoyaltyAccount(ctx, q, account); err != nil {
		return err
	}
	if err := store.InsertLoyaltyTransaction(ctx, q, account.ID, &o.ID, store.TxRedemption, amount.Neg()); err != nil {
		return err
	}
	o.BonusSpent = amount
	o.TotalAmount = o.ItemsTotal.Add(o.DeliveryFee).Add(o.SmallOrderFee).Sub(amount)
	return nil
}

// onOrderDelivered credits bonuses on items minus bonuses spent (no delivery fee).
func (s *Service) onOrderDelivered(ctx context.Context, q db.DBTX, o *store.Order) error {
	percent := o.BonusAccrualPercent
	if percent == nil || percent.Sign() <= 0 {
		return nil
	}
	if exists, err := txExists(ctx, q, o.ID, store.TxAccrual); err != nil || exists {
		return err
	}
	base := o.ItemsTotal.Sub(o.BonusSpent).Mul(*percent).Div(hundred)
	amount := wholeTenge(&base)
	if amount.Sign() <= 0 {
		return nil
	}
	account, err := lockOrCreateAccount(ctx, q, o.UserID, o.CafeID)
	if err != nil {
		return err
	}
	if program, err := store.GetLoyaltyProgram(ctx, q, o.CafeID); err == nil {
		if err := s.expireIfStale(ctx, q, account, program, time.Now()); err != nil {
			return err
		}
	} else if !errors.Is(err, store.ErrNotFound) {
		return err
	}
	account.Balance = account.Balance.Add(amount)
	account.LifetimeEarned = account.LifetimeEarned.Add(amount)
	account.LastActivityAt = time.Now()
	if err := store.UpdateLoyaltyAccount(ctx, q, account); err != nil {
		return err
	}
	if err := store.InsertLoyaltyTransaction(ctx, q, account.ID, &o.ID, store.TxAccrual, amount); err != nil {
		return err
	}
	o.BonusEarned = amount
	return nil
}

// onOrderCancelled returns spent bonuses and takes back earned ones (never below zero).
func (s *Service) onOrderCancelled(ctx context.Context, q db.DBTX, o *store.Order) error {
	if err := s.refundRedemption(ctx, q, o); err != nil {
		return err
	}
	accrual, err := store.GetLoyaltyTransaction(ctx, q, o.ID, store.TxAccrual)
	if errors.Is(err, store.ErrNotFound) {
		return nil
	}
	if err != nil {
		return err
	}
	if exists, err := txExists(ctx, q, o.ID, store.TxAccrualReversal); err != nil || exists {
		return err
	}
	account, err := lockOrCreateAccount(ctx, q, o.UserID, o.CafeID)
	if err != nil {
		return err
	}
	// If part of it was already spent, take back what is left; the rest is the venue's loss.
	amount := decimal.Min(accrual.Amount, account.Balance)
	account.Balance = account.Balance.Sub(amount)
	account.LifetimeEarned = decimal.Max(account.LifetimeEarned.Sub(accrual.Amount), decimal.Zero)
	if err := store.UpdateLoyaltyAccount(ctx, q, account); err != nil {
		return err
	}
	if err := store.InsertLoyaltyTransaction(ctx, q, account.ID, &o.ID, store.TxAccrualReversal, amount.Neg()); err != nil {
		return err
	}
	o.BonusEarned = decimal.Zero
	return nil
}

func (s *Service) refundRedemption(ctx context.Context, q db.DBTX, o *store.Order) error {
	redemption, err := store.GetLoyaltyTransaction(ctx, q, o.ID, store.TxRedemption)
	if errors.Is(err, store.ErrNotFound) {
		return nil
	}
	if err != nil {
		return err
	}
	if exists, err := txExists(ctx, q, o.ID, store.TxRedemptionRefund); err != nil || exists {
		return err
	}
	account, err := lockOrCreateAccount(ctx, q, o.UserID, o.CafeID)
	if err != nil {
		return err
	}
	amount := redemption.Amount.Neg()
	account.Balance = account.Balance.Add(amount)
	if err := store.UpdateLoyaltyAccount(ctx, q, account); err != nil {
		return err
	}
	return store.InsertLoyaltyTransaction(ctx, q, account.ID, &o.ID, store.TxRedemptionRefund, amount)
}

func txExists(ctx context.Context, q db.DBTX, orderID uuid.UUID, txType string) (bool, error) {
	_, err := store.GetLoyaltyTransaction(ctx, q, orderID, txType)
	if errors.Is(err, store.ErrNotFound) {
		return false, nil
	}
	return err == nil, err
}

func lockOrCreateAccount(ctx context.Context, q db.DBTX, clientID, restaurantID uuid.UUID) (*store.LoyaltyAccount, error) {
	if err := store.InsertLoyaltyAccountIfMissing(ctx, q, clientID, restaurantID); err != nil {
		return nil, err
	}
	return store.LockLoyaltyAccount(ctx, q, clientID, restaurantID)
}

// expireIfStale burns the balance after the program's inactivity period.
func (s *Service) expireIfStale(ctx context.Context, q db.DBTX, a *store.LoyaltyAccount, p *store.LoyaltyProgram, now time.Time) error {
	if a.Balance.Sign() <= 0 || !isExpired(a, p, now) {
		return nil
	}
	amount := a.Balance
	a.Balance = decimal.Zero
	if err := store.UpdateLoyaltyAccount(ctx, q, a); err != nil {
		return err
	}
	return store.InsertLoyaltyTransaction(ctx, q, a.ID, nil, store.TxExpiry, amount.Neg())
}

func expiresAt(a *store.LoyaltyAccount, p *store.LoyaltyProgram) time.Time {
	return a.LastActivityAt.Add(time.Duration(p.InactivityExpiryDays) * 24 * time.Hour)
}

func isExpired(a *store.LoyaltyAccount, p *store.LoyaltyProgram, now time.Time) bool {
	return p != nil && expiresAt(a, p).Before(now)
}

// --- Client side --------------------------------------------------------------------------------

// LoyaltyBalances lists the client's bonuses per venue; expired or empty ones are hidden.
func (s *Service) LoyaltyBalances(ctx context.Context, clientID uuid.UUID) ([]LoyaltyBalanceResponse, error) {
	accounts, err := store.ListLoyaltyAccounts(ctx, s.pool, clientID)
	if err != nil || len(accounts) == 0 {
		return []LoyaltyBalanceResponse{}, err
	}
	ids := make([]uuid.UUID, 0, len(accounts))
	for _, a := range accounts {
		ids = append(ids, a.RestaurantID)
	}
	programs, err := store.LoyaltyProgramsByRestaurant(ctx, s.pool, ids)
	if err != nil {
		return nil, err
	}
	rs, err := store.ListRestaurantsByIDs(ctx, s.pool, ids)
	if err != nil {
		return nil, err
	}
	restaurants := map[uuid.UUID]*store.Restaurant{}
	for _, r := range rs {
		restaurants[r.ID] = r
	}
	now := time.Now()
	out := []LoyaltyBalanceResponse{}
	for _, a := range accounts {
		p, r := programs[a.RestaurantID], restaurants[a.RestaurantID]
		b := LoyaltyBalanceResponse{RestaurantID: a.RestaurantID.String(), Balance: a.Balance}
		if isExpired(a, p, now) {
			b.Balance = decimal.Zero
		}
		if b.Balance.Sign() <= 0 {
			continue
		}
		if r != nil {
			b.VenueKey, b.RestaurantName = r.AppKey, r.DisplayName()
		}
		if p != nil {
			exp := expiresAt(a, p).UTC()
			b.ExpiresAt, b.Accruing = &exp, p.Enabled
			b.AccrualPercent, b.MaxRedeemPercent = &p.AccrualPercent, &p.MaxRedeemPercent
		}
		out = append(out, b)
	}
	return out, nil
}

// --- Venue side ---------------------------------------------------------------------------------

func toProgramResponse(p *store.LoyaltyProgram) *LoyaltyProgramResponse {
	return &LoyaltyProgramResponse{Enabled: p.Enabled, AccrualPercent: p.AccrualPercent,
		MaxRedeemPercent: p.MaxRedeemPercent, InactivityExpiryDays: p.InactivityExpiryDays,
		RulesUpdatedAt: utc(p.RulesUpdatedAt)}
}

func (s *Service) LoyaltyProgram(ctx context.Context, ownerID uuid.UUID) (*LoyaltyProgramResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	p, err := store.GetLoyaltyProgram(ctx, s.pool, r.ID)
	if err != nil {
		return nil, orNotFound(err, "No bonus program yet")
	}
	return toProgramResponse(p), nil
}

type LoyaltyProgramUpsertRequest struct {
	Enabled              bool             `json:"enabled"`
	AccrualPercent       *decimal.Decimal `json:"accrualPercent"`
	MaxRedeemPercent     *decimal.Decimal `json:"maxRedeemPercent"`
	InactivityExpiryDays int              `json:"inactivityExpiryDays"`
}

// UpsertLoyaltyProgram creates or changes the venue's rules (limits are checked on the
// request and again by the database).
func (s *Service) UpsertLoyaltyProgram(ctx context.Context, ownerID uuid.UUID, req LoyaltyProgramUpsertRequest) (*LoyaltyProgramResponse, error) {
	r, err := s.ownedRestaurant(ctx, s.pool, ownerID)
	if err != nil {
		return nil, err
	}
	var out *LoyaltyProgramResponse
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		existing, err := store.GetLoyaltyProgram(ctx, tx, r.ID)
		if err != nil && !errors.Is(err, store.ErrNotFound) {
			return err
		}
		p := &store.LoyaltyProgram{RestaurantID: r.ID, Enabled: req.Enabled, AccrualPercent: *req.AccrualPercent,
			MaxRedeemPercent: *req.MaxRedeemPercent, InactivityExpiryDays: int32(req.InactivityExpiryDays),
			RulesUpdatedAt: time.Now()}
		if existing != nil {
			changed := !existing.AccrualPercent.Equal(p.AccrualPercent) ||
				!existing.MaxRedeemPercent.Equal(p.MaxRedeemPercent) ||
				existing.InactivityExpiryDays != p.InactivityExpiryDays || existing.Enabled != p.Enabled
			if !changed {
				p.RulesUpdatedAt = existing.RulesUpdatedAt
			}
		}
		if err := store.UpsertLoyaltyProgram(ctx, tx, p); err != nil {
			return err
		}
		out = toProgramResponse(p)
		return nil
	})
	return out, err
}
