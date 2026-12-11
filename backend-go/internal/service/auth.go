package service

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"fmt"
	"math/big"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/redis/go-redis/v9"
	"golang.org/x/crypto/bcrypt"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/httpx"
	"lowlight/backend/internal/store"
)

// --- Tokens -----------------------------------------------------------------------------------

// signingMethod picks the HMAC strength from the key length, the same way the former
// backend's JWT library did, so tokens stay interchangeable.
func (s *Service) signingMethod() jwt.SigningMethod {
	switch n := len(s.cfg.JWTSecret); {
	case n >= 64:
		return jwt.SigningMethodHS512
	case n >= 48:
		return jwt.SigningMethodHS384
	default:
		return jwt.SigningMethodHS256
	}
}

func (s *Service) accessToken(c *store.Client) (string, error) {
	now := time.Now()
	claims := jwt.MapClaims{
		"sub":       c.ID.String(),
		"role":      c.Role,
		"anonymous": c.Anonymous,
		"iat":       now.Unix(),
		"exp":       now.Add(s.cfg.AccessTokenTTL).Unix(),
	}
	if c.Email != nil {
		claims["email"] = *c.Email
	}
	return jwt.NewWithClaims(s.signingMethod(), claims).SignedString([]byte(s.cfg.JWTSecret))
}

// ParseAccessToken validates a JWT and returns the principal it names.
func (s *Service) ParseAccessToken(token string) (*httpx.Principal, error) {
	claims := jwt.MapClaims{}
	_, err := jwt.ParseWithClaims(token, claims, func(t *jwt.Token) (any, error) {
		if _, ok := t.Method.(*jwt.SigningMethodHMAC); !ok {
			return nil, fmt.Errorf("unexpected signing method %v", t.Header["alg"])
		}
		return []byte(s.cfg.JWTSecret), nil
	}, jwt.WithExpirationRequired())
	if err != nil {
		return nil, apperr.InvalidToken("Invalid or expired access token")
	}
	sub, _ := claims.GetSubject()
	id, err := uuid.Parse(sub)
	if err != nil {
		return nil, apperr.InvalidToken("Invalid or expired access token")
	}
	p := &httpx.Principal{ID: id}
	p.Email, _ = claims["email"].(string)
	p.Role, _ = claims["role"].(string)
	p.Anonymous, _ = claims["anonymous"].(bool)
	return p, nil
}

func hashRefreshToken(token string) string {
	sum := sha256.Sum256([]byte(token))
	return base64.StdEncoding.EncodeToString(sum[:])
}

// issueTokens returns a fresh access token plus an opaque refresh token; only the
// refresh token's SHA-256 is stored, so a leaked dump hands out no usable tokens.
func (s *Service) issueTokens(ctx context.Context, q db.DBTX, c *store.Client) (*AuthResponse, error) {
	access, err := s.accessToken(c)
	if err != nil {
		return nil, err
	}
	raw := make([]byte, 48)
	if _, err := rand.Read(raw); err != nil {
		return nil, err
	}
	refresh := base64.RawURLEncoding.EncodeToString(raw)
	if err := store.InsertRefreshToken(ctx, q, c.ID, hashRefreshToken(refresh), time.Now().Add(s.cfg.RefreshTokenTTL)); err != nil {
		return nil, err
	}
	return &AuthResponse{
		AccessToken:      access,
		RefreshToken:     refresh,
		ExpiresInSeconds: int64(s.cfg.AccessTokenTTL.Seconds()),
		User: UserSummary{ID: c.ID.String(), Email: c.Email, FullName: c.FullName, Role: c.Role,
			Anonymous: c.Anonymous},
	}, nil
}

// --- Sign-up / sign-in --------------------------------------------------------------------------

type RegisterRequest struct {
	Email          string `json:"email"`
	Password       string `json:"password"`
	FullName       string `json:"fullName"`
	ConsentVersion string `json:"consentVersion"` // Terms/Privacy version ticked on the sign-up screen
}

func (s *Service) Register(ctx context.Context, req RegisterRequest) (*AuthResponse, error) {
	hash, err := bcrypt.GenerateFromPassword([]byte(req.Password), 10)
	if err != nil {
		return nil, err
	}
	var resp *AuthResponse
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		exists, err := store.EmailExists(ctx, tx, req.Email)
		if err != nil {
			return err
		}
		if exists {
			return apperr.Conflict("An account with this email already exists")
		}
		now := time.Now()
		hashStr := string(hash)
		c := &store.Client{Email: &req.Email, PasswordHash: &hashStr, FullName: &req.FullName, Role: "client",
			ConsentVersion: &req.ConsentVersion, ConsentAcceptedAt: &now}
		if err := store.InsertClient(ctx, tx, c); err != nil {
			if db.IsUniqueViolation(err) {
				return apperr.Conflict("An account with this email already exists")
			}
			return err
		}
		resp, err = s.issueTokens(ctx, tx, c)
		return err
	})
	return resp, err
}

func (s *Service) Login(ctx context.Context, email, password string) (*AuthResponse, error) {
	c, err := store.GetClientByEmail(ctx, s.pool, email)
	if errors.Is(err, store.ErrNotFound) {
		return nil, apperr.BadCredentials("Invalid email or password")
	}
	if err != nil {
		return nil, err
	}
	if c.PasswordHash == nil || bcrypt.CompareHashAndPassword([]byte(*c.PasswordHash), []byte(password)) != nil {
		return nil, apperr.BadCredentials("Invalid email or password")
	}
	return s.issueTokens(ctx, s.pool, c)
}

// LoginWithGoogle finds or creates a client from a verified Google ID token. An existing
// account with the same Google-verified email is linked rather than duplicated.
func (s *Service) LoginWithGoogle(ctx context.Context, idToken string) (*AuthResponse, error) {
	payload, err := s.google.Verify(ctx, idToken)
	if err != nil {
		return nil, err
	}
	var resp *AuthResponse
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		c, err := store.GetClientByGoogleSub(ctx, tx, payload.Sub)
		if err != nil && !errors.Is(err, store.ErrNotFound) {
			return err
		}
		if c == nil && payload.EmailVerified && payload.Email != "" {
			c, err = store.GetClientByEmail(ctx, tx, payload.Email)
			if err != nil && !errors.Is(err, store.ErrNotFound) {
				return err
			}
			if c != nil {
				c.GoogleSub = &payload.Sub
				if err := store.UpdateClient(ctx, tx, c); err != nil {
					return err
				}
			}
		}
		if c == nil {
			c = &store.Client{GoogleSub: &payload.Sub, Role: "client"}
			if payload.Email != "" {
				c.Email = &payload.Email
			}
			if payload.Name != "" {
				c.FullName = &payload.Name
			}
			if err := store.InsertClient(ctx, tx, c); err != nil {
				return err
			}
		}
		resp, err = s.issueTokens(ctx, tx, c)
		return err
	})
	return resp, err
}

// ContinueAsGuest gives every install a real user id at once, upgradeable later.
func (s *Service) ContinueAsGuest(ctx context.Context) (*AuthResponse, error) {
	var resp *AuthResponse
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		c := &store.Client{Anonymous: true, Role: "client"}
		if err := store.InsertClient(ctx, tx, c); err != nil {
			return err
		}
		var err error
		resp, err = s.issueTokens(ctx, tx, c)
		return err
	})
	return resp, err
}

// Refresh validates and revokes the refresh token (rotation), then issues a new pair.
func (s *Service) Refresh(ctx context.Context, refreshToken string) (*AuthResponse, error) {
	var resp *AuthResponse
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		t, err := store.GetRefreshTokenForUpdate(ctx, tx, hashRefreshToken(refreshToken))
		if errors.Is(err, store.ErrNotFound) {
			return apperr.InvalidToken("Unknown refresh token")
		}
		if err != nil {
			return err
		}
		if t.Revoked || t.ExpiresAt.Before(time.Now()) {
			return apperr.InvalidToken("Refresh token expired or already used")
		}
		if err := store.RevokeRefreshToken(ctx, tx, t.ID); err != nil {
			return err
		}
		c, err := store.GetClient(ctx, tx, t.UserID)
		if err != nil {
			return orNotFound(err, "User not found")
		}
		resp, err = s.issueTokens(ctx, tx, c)
		return err
	})
	return resp, err
}

func (s *Service) Logout(ctx context.Context, userID uuid.UUID) error {
	return store.RevokeAllRefreshTokens(ctx, s.pool, userID)
}

// --- Phone OTP ----------------------------------------------------------------------------------

func otpKey(phone string) string { return "otp:" + phone }

// SendPhoneOTP sends a 4-digit code via the chosen channel. Telegram requires the phone to
// have shared its contact with the bot first; SMS/WhatsApp find-or-create the client. The
// code is stored only after a successful send.
func (s *Service) SendPhoneOTP(ctx context.Context, phone, channel string) error {
	n, err := rand.Int(rand.Reader, big.NewInt(9000))
	if err != nil {
		return err
	}
	code := fmt.Sprint(1000 + n.Int64())
	switch channel {
	case "sms":
		if err := s.findOrCreateByPhone(ctx, phone); err != nil {
			return err
		}
		if _, err := s.sms.SendSMS(ctx, phone, "Mazir кіру коды: "+code); err != nil {
			return err
		}
	case "whatsapp":
		if err := s.findOrCreateByPhone(ctx, phone); err != nil {
			return err
		}
		if err := s.whatsapp.SendOTP(ctx, phone, code); err != nil {
			return err
		}
	default:
		c, err := store.GetClientByPhone(ctx, s.pool, phone)
		if err != nil && !errors.Is(err, store.ErrNotFound) {
			return err
		}
		if c == nil || c.TelegramChatID == nil {
			return apperr.TelegramNotLinked("Бұл нөмір Telegram-ботпен байланыстырылмаған")
		}
		if err := s.telegram.SendMessage(ctx, *c.TelegramChatID, "🔒 Mazir қызметіне кіру коды: "+code, nil); err != nil {
			return err
		}
	}
	return s.redis.Set(ctx, otpKey(phone), code, s.cfg.OTPTTL).Err()
}

func (s *Service) findOrCreateByPhone(ctx context.Context, phone string) error {
	_, err := store.GetClientByPhone(ctx, s.pool, phone)
	if errors.Is(err, store.ErrNotFound) {
		return store.InsertClient(ctx, s.pool, &store.Client{Phone: &phone, Role: "client"})
	}
	return err
}

func (s *Service) VerifyPhoneOTP(ctx context.Context, phone, code string) (*AuthResponse, error) {
	saved, err := s.redis.Get(ctx, otpKey(phone)).Result()
	if errors.Is(err, redis.Nil) || (err == nil && saved != code) {
		return nil, apperr.BadCredentials("Код қате немесе оның мерзімі өтіп кетті")
	}
	if err != nil {
		return nil, err
	}
	s.redis.Del(ctx, otpKey(phone))
	c, err := store.GetClientByPhone(ctx, s.pool, phone)
	if err != nil {
		return nil, orNotFound(err, "User not found")
	}
	return s.issueTokens(ctx, s.pool, c)
}

// LinkTelegram links a phone shared as a Telegram contact to the chat that shared it.
func (s *Service) LinkTelegram(ctx context.Context, rawPhone string, chatID int64) error {
	phone := rawPhone
	if !strings.HasPrefix(phone, "+") {
		phone = "+" + phone // contacts arrive without "+"; the app sends E.164
	}
	return s.inTx(ctx, func(tx pgx.Tx) error {
		c, err := store.GetClientByPhone(ctx, tx, phone)
		if errors.Is(err, store.ErrNotFound) {
			return store.InsertClient(ctx, tx, &store.Client{Phone: &phone, TelegramChatID: &chatID, Role: "client"})
		}
		if err != nil {
			return err
		}
		c.TelegramChatID = &chatID
		return store.UpdateClient(ctx, tx, c)
	})
}

// --- Profile ------------------------------------------------------------------------------------

func toProfile(c *store.Client) *ProfileResponse {
	return &ProfileResponse{ID: c.ID.String(), Email: c.Email, FullName: c.FullName, Phone: c.Phone,
		Anonymous: c.Anonymous, NotifyOrderUpdates: c.NotifyOrderUpdates, NotifyPromotions: c.NotifyPromotions}
}

func (s *Service) Profile(ctx context.Context, userID uuid.UUID) (*ProfileResponse, error) {
	c, err := store.GetClient(ctx, s.pool, userID)
	if err != nil {
		return nil, orNotFound(err, "Profile not found")
	}
	return toProfile(c), nil
}

type UpdateProfileRequest struct {
	FullName           *string `json:"fullName"`
	Phone              *string `json:"phone"`
	NotifyOrderUpdates *bool   `json:"notifyOrderUpdates"`
	NotifyPromotions   *bool   `json:"notifyPromotions"`
}

func (s *Service) UpdateProfile(ctx context.Context, userID uuid.UUID, req UpdateProfileRequest) (*ProfileResponse, error) {
	var out *ProfileResponse
	err := s.inTx(ctx, func(tx pgx.Tx) error {
		c, err := store.GetClient(ctx, tx, userID)
		if err != nil {
			return orNotFound(err, "Profile not found")
		}
		if req.FullName != nil {
			c.FullName = req.FullName
		}
		if req.Phone != nil {
			c.Phone = req.Phone
		}
		if req.NotifyOrderUpdates != nil {
			c.NotifyOrderUpdates = *req.NotifyOrderUpdates
		}
		if req.NotifyPromotions != nil {
			c.NotifyPromotions = *req.NotifyPromotions
		}
		if err := store.UpdateClient(ctx, tx, c); err != nil {
			return err
		}
		out = toProfile(c)
		return nil
	})
	return out, err
}

// DeleteAccount scrubs personal data and revokes sessions rather than deleting the row:
// orders and reservations keep a not-null reference to the client.
func (s *Service) DeleteAccount(ctx context.Context, userID uuid.UUID) error {
	return s.inTx(ctx, func(tx pgx.Tx) error {
		c, err := store.GetClient(ctx, tx, userID)
		if err != nil {
			return orNotFound(err, "Profile not found")
		}
		c.Email, c.PasswordHash, c.FullName, c.Phone, c.FCMToken = nil, nil, nil, nil, nil
		c.Anonymous = true
		c.NotifyOrderUpdates, c.NotifyPromotions = false, false
		if err := store.UpdateClient(ctx, tx, c); err != nil {
			return err
		}
		return store.RevokeAllRefreshTokens(ctx, tx, userID)
	})
}
