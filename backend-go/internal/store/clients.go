package store

import (
	"context"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"lowlight/backend/internal/db"
)

const clientCols = `id, email, password_hash, google_sub, full_name, phone, telegram_chat_id, is_anonymous, role,
	loyalty_points, fcm_token, notify_order_updates, notify_promotions, consent_version, consent_accepted_at,
	created_at, updated_at`

func scanClient(row pgx.Row) (*Client, error) {
	var c Client
	err := row.Scan(&c.ID, &c.Email, &c.PasswordHash, &c.GoogleSub, &c.FullName, &c.Phone, &c.TelegramChatID,
		&c.Anonymous, &c.Role, &c.LoyaltyPoints, &c.FCMToken, &c.NotifyOrderUpdates, &c.NotifyPromotions,
		&c.ConsentVersion, &c.ConsentAcceptedAt, &c.CreatedAt, &c.UpdatedAt)
	if err != nil {
		return nil, notFound(err)
	}
	return &c, nil
}

func GetClient(ctx context.Context, q db.DBTX, id uuid.UUID) (*Client, error) {
	return scanClient(q.QueryRow(ctx, `select `+clientCols+` from clients where id = $1`, id))
}

func GetClientByEmail(ctx context.Context, q db.DBTX, email string) (*Client, error) {
	return scanClient(q.QueryRow(ctx, `select `+clientCols+` from clients where email = $1`, email))
}

func GetClientByGoogleSub(ctx context.Context, q db.DBTX, sub string) (*Client, error) {
	return scanClient(q.QueryRow(ctx, `select `+clientCols+` from clients where google_sub = $1`, sub))
}

// GetClientByPhone returns the oldest account with this phone (phone is not unique).
func GetClientByPhone(ctx context.Context, q db.DBTX, phone string) (*Client, error) {
	return scanClient(q.QueryRow(ctx, `select `+clientCols+` from clients where phone = $1 order by created_at limit 1`, phone))
}

func EmailExists(ctx context.Context, q db.DBTX, email string) (bool, error) {
	var exists bool
	err := q.QueryRow(ctx, `select exists(select 1 from clients where email = $1)`, email).Scan(&exists)
	return exists, err
}

// InsertClient stores a new client and fills in its id and timestamps.
func InsertClient(ctx context.Context, q db.DBTX, c *Client) error {
	if c.Role == "" {
		c.Role = "client"
	}
	return q.QueryRow(ctx, `
		insert into clients (email, password_hash, google_sub, full_name, phone, telegram_chat_id, is_anonymous, role,
			consent_version, consent_accepted_at)
		values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
		returning id, loyalty_points, notify_order_updates, notify_promotions, created_at, updated_at`,
		c.Email, c.PasswordHash, c.GoogleSub, c.FullName, c.Phone, c.TelegramChatID, c.Anonymous, c.Role,
		c.ConsentVersion, c.ConsentAcceptedAt,
	).Scan(&c.ID, &c.LoyaltyPoints, &c.NotifyOrderUpdates, &c.NotifyPromotions, &c.CreatedAt, &c.UpdatedAt)
}

// UpdateClient writes back every mutable column.
func UpdateClient(ctx context.Context, q db.DBTX, c *Client) error {
	c.UpdatedAt = time.Now()
	_, err := q.Exec(ctx, `
		update clients set email = $2, password_hash = $3, google_sub = $4, full_name = $5, phone = $6,
			telegram_chat_id = $7, is_anonymous = $8, role = $9, fcm_token = $10, notify_order_updates = $11,
			notify_promotions = $12, consent_version = $13, consent_accepted_at = $14, updated_at = $15
		where id = $1`,
		c.ID, c.Email, c.PasswordHash, c.GoogleSub, c.FullName, c.Phone, c.TelegramChatID, c.Anonymous, c.Role,
		c.FCMToken, c.NotifyOrderUpdates, c.NotifyPromotions, c.ConsentVersion, c.ConsentAcceptedAt, c.UpdatedAt)
	return err
}

// --- Refresh tokens ---------------------------------------------------------------------

func InsertRefreshToken(ctx context.Context, q db.DBTX, userID uuid.UUID, hash string, expiresAt time.Time) error {
	_, err := q.Exec(ctx, `insert into refresh_tokens (user_id, token_hash, expires_at) values ($1, $2, $3)`,
		userID, hash, expiresAt)
	return err
}

// GetRefreshTokenForUpdate locks the row so two parallel refreshes cannot both rotate it.
func GetRefreshTokenForUpdate(ctx context.Context, q db.DBTX, hash string) (*RefreshToken, error) {
	var t RefreshToken
	err := q.QueryRow(ctx, `select id, user_id, token_hash, expires_at, revoked from refresh_tokens
		where token_hash = $1 for update`, hash).Scan(&t.ID, &t.UserID, &t.TokenHash, &t.ExpiresAt, &t.Revoked)
	if err != nil {
		return nil, notFound(err)
	}
	return &t, nil
}

func RevokeRefreshToken(ctx context.Context, q db.DBTX, id uuid.UUID) error {
	_, err := q.Exec(ctx, `update refresh_tokens set revoked = true where id = $1`, id)
	return err
}

func RevokeAllRefreshTokens(ctx context.Context, q db.DBTX, userID uuid.UUID) error {
	_, err := q.Exec(ctx, `update refresh_tokens set revoked = true where user_id = $1`, userID)
	return err
}
