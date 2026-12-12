// Package service holds the business logic behind every endpoint.
package service

import (
	"context"
	"errors"
	"log/slog"
	"sync"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/cache"
	"lowlight/backend/internal/config"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/integrations/google"
	"lowlight/backend/internal/integrations/iiko"
	"lowlight/backend/internal/integrations/mobizon"
	"lowlight/backend/internal/integrations/storage"
	"lowlight/backend/internal/integrations/telegram"
	"lowlight/backend/internal/integrations/whatsapp"
	"lowlight/backend/internal/store"
	"lowlight/backend/internal/ws"
)

type Service struct {
	cfg      *config.Config
	pool     *pgxpool.Pool
	redis    *redis.Client
	cache    *cache.Cache
	hub      *ws.Hub
	storage  *storage.Store
	google   *google.Verifier
	telegram *telegram.Client
	sms      *mobizon.Client
	whatsapp *whatsapp.Client
	iiko     *iiko.Client

	background sync.WaitGroup // async iiko dispatches, awaited on shutdown
}

type Deps struct {
	Config   *config.Config
	Pool     *pgxpool.Pool
	Redis    *redis.Client
	Hub      *ws.Hub
	Storage  *storage.Store
	Telegram *telegram.Client
}

func New(d Deps) *Service {
	cfg := d.Config
	freeDeliveryForAll = cfg.Delivery.FreeForAll
	venueCouriersOnly = cfg.Delivery.VenueCouriersOnly
	return &Service{
		cfg:      cfg,
		pool:     d.Pool,
		redis:    d.Redis,
		cache:    cache.New(d.Redis),
		hub:      d.Hub,
		storage:  d.Storage,
		google:   google.NewVerifier(cfg.GoogleClientID),
		telegram: d.Telegram,
		sms:      mobizon.NewClient(cfg.MobizonAPIKey),
		whatsapp: whatsapp.NewClient(whatsapp.Config{
			AccessToken: cfg.WhatsAppAccessToken, PhoneNumberID: cfg.WhatsAppPhoneNumberID,
			APIVersion: cfg.WhatsAppAPIVersion, TemplateName: cfg.WhatsAppTemplateName,
			LanguageCode: cfg.WhatsAppLanguageCode,
		}),
		iiko: iiko.NewClient(iiko.Config{
			BaseURL: cfg.Iiko.BaseURL, DefaultAPILogin: cfg.Iiko.DefaultAPILogin,
			ConnectTimeout: cfg.Iiko.ConnectTimeout, ReadTimeout: cfg.Iiko.ReadTimeout,
			TokenCacheTTL: cfg.Iiko.TokenCacheTTL,
		}, d.Redis),
	}
}

// Wait blocks until background work (iiko dispatches) has finished.
func (s *Service) Wait() { s.background.Wait() }

func (s *Service) inTx(ctx context.Context, fn func(tx pgx.Tx) error) error {
	return db.InTx(ctx, s.pool, fn)
}

// goBackground runs fn detached from the request, tracked for graceful shutdown.
func (s *Service) goBackground(name string, fn func(ctx context.Context) error) {
	s.background.Add(1)
	go func() {
		defer s.background.Done()
		if err := fn(context.Background()); err != nil {
			slog.Error("background task failed", "task", name, "err", err)
		}
	}()
}

// orNotFound turns store.ErrNotFound into a 404 with the given message.
func orNotFound(err error, format string, args ...any) error {
	if errors.Is(err, store.ErrNotFound) {
		return apperr.NotFound(format, args...)
	}
	return err
}

// ownedRestaurant is "the restaurant the caller manages" for every staff endpoint.
func (s *Service) ownedRestaurant(ctx context.Context, q db.DBTX, ownerID uuid.UUID) (*store.Restaurant, error) {
	r, err := store.GetRestaurantByOwner(ctx, q, ownerID)
	if errors.Is(err, store.ErrNotFound) {
		return nil, apperr.Forbidden("You don't manage any restaurant")
	}
	return r, err
}

// FindStaffRestaurant returns the restaurant the user owns, or nil (kitchen WebSocket gate).
func (s *Service) FindStaffRestaurant(ctx context.Context, ownerID uuid.UUID) (*uuid.UUID, error) {
	r, err := store.GetRestaurantByOwner(ctx, s.pool, ownerID)
	if errors.Is(err, store.ErrNotFound) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	return &r.ID, nil
}
