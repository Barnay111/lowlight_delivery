// Command server runs the Lowlight delivery backend: REST API, kitchen WebSocket and the
// Telegram OTP bot poller.
package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
	_ "time/tzdata" // Asia/Almaty must resolve even in images without zoneinfo

	"github.com/redis/go-redis/v9"
	"github.com/shopspring/decimal"

	backend "lowlight/backend"
	"lowlight/backend/internal/api"
	"lowlight/backend/internal/config"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/integrations/storage"
	"lowlight/backend/internal/integrations/telegram"
	"lowlight/backend/internal/service"
	"lowlight/backend/internal/ws"
)

func main() {
	level := slog.LevelInfo
	if os.Getenv("LOG_LEVEL") == "debug" {
		level = slog.LevelDebug
	}
	slog.SetDefault(slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: level})))
	if err := run(); err != nil {
		slog.Error("server stopped", "err", err)
		os.Exit(1)
	}
}

func run() error {
	// Amounts go out as JSON numbers (12500.5), not strings, like the apps expect.
	decimal.MarshalJSONWithoutQuotes = true
	// Keep the column scale (600.00, not 600), exactly as the Java backend printed BigDecimal.
	decimal.TrimTrailingZeros = false

	cfg, err := config.Load()
	if err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	pool, err := db.Connect(ctx, cfg.DatabaseURL())
	if err != nil {
		return err
	}
	defer pool.Close()
	if err := db.Migrate(ctx, pool, backend.Migrations()); err != nil {
		return err
	}

	rdb := redis.NewClient(&redis.Options{Addr: cfg.RedisAddr()})
	defer rdb.Close()
	if err := rdb.Ping(ctx).Err(); err != nil {
		slog.Warn("Redis is unreachable; caching is off and OTP login will fail until it is up", "err", err)
	}

	store, err := storage.New(cfg.R2)
	if err != nil {
		return err
	}
	tg := telegram.NewClient(cfg.TelegramBotToken)
	hub := ws.NewHub()
	svc := service.New(service.Deps{Config: cfg, Pool: pool, Redis: rdb, Hub: hub, Storage: store, Telegram: tg})

	if cfg.TelegramBotToken != "" {
		go telegram.Poll(ctx, tg, svc)
	} else {
		slog.Info("TELEGRAM_BOT_TOKEN is not set; Telegram OTP bot is off")
	}

	srv := &http.Server{
		Addr: ":" + cfg.Port,
		Handler: api.NewRouter(api.Options{
			Service: svc, Hub: hub, Storage: store, CatalogFiles: backend.CatalogFiles(), TablePageHTML: backend.TablePage(),
			UploadsDir: cfg.UploadsDir, WebhookSecret: cfg.PaymentsWebhookSecret,
			WhatsAppVerifyToken: cfg.WhatsAppVerifyToken,
		}),
		ReadHeaderTimeout: 10 * time.Second,
	}
	errc := make(chan error, 1)
	go func() {
		slog.Info("listening", "addr", srv.Addr)
		errc <- srv.ListenAndServe()
	}()

	select {
	case err := <-errc:
		if !errors.Is(err, http.ErrServerClosed) {
			return err
		}
	case <-ctx.Done():
		slog.Info("shutting down")
	}
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()
	err = srv.Shutdown(shutdownCtx)
	svc.Wait()
	return err
}
