// Package config reads the backend's settings from environment variables. Variable names
// and defaults match the former Spring Boot application.yml, so the same .env keeps working.
package config

import (
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/shopspring/decimal"
)

type Config struct {
	Port string

	DBHost, DBPort, DBName, DBUser, DBPassword string
	RedisHost, RedisPort                       string

	JWTSecret       string
	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration

	GoogleClientID string

	TelegramBotToken    string
	TelegramBotUsername string
	OTPTTL              time.Duration

	MobizonAPIKey string

	WhatsAppVerifyToken   string
	WhatsAppAccessToken   string
	WhatsAppPhoneNumberID string
	WhatsAppAPIVersion    string
	WhatsAppTemplateName  string
	WhatsAppLanguageCode  string

	PaymentsWebhookSecret string
	UploadsDir            string

	// PublicBaseURL is where guests reach this server; table QR codes encode PublicBaseURL/t/<token>.
	PublicBaseURL string
	// PaymentDemoCheckout serves a stand-in checkout page for table (QR) orders until a real
	// Kaspi Pay / Halyk Epay merchant is wired up. Never enable it in production: the guest
	// marks the order paid themselves.
	PaymentDemoCheckout bool

	R2 R2Config

	Iiko IikoConfig

	CourierCommissionPercent int
	Delivery                 DeliveryConfig
}

type R2Config struct {
	Endpoint, AccessKeyID, SecretAccessKey, Bucket, PublicDomain string
	KeyPrefix, CacheControl                                      string
}

// Configured is false when the deployment has no R2 credentials wired up yet.
func (r R2Config) Configured() bool {
	return r.Endpoint != "" && r.AccessKeyID != "" && r.SecretAccessKey != "" && r.Bucket != ""
}

// PublicBase is the public URL without a trailing slash, so callers can append "/key".
func (r R2Config) PublicBase() string {
	return strings.TrimSuffix(r.PublicDomain, "/")
}

type IikoConfig struct {
	BaseURL         string
	DefaultAPILogin string
	ConnectTimeout  time.Duration
	ReadTimeout     time.Duration
	TokenCacheTTL   time.Duration
}

// DeliveryConfig holds the delivery-pricing knobs (see service.Pricing).
type DeliveryConfig struct {
	BaseFare            decimal.Decimal
	IncludedKm          float64
	PricePerKm          decimal.Decimal
	MaxKm               float64
	RoadFactor          float64
	DefaultKm           float64
	FreeThreshold       decimal.Decimal
	SmallOrderThreshold decimal.Decimal
	SmallOrderFee       decimal.Decimal
	// FreeForAll makes delivery free at every venue: customers pay nothing for delivery
	// (no distance fee, no surge, no small-order fee), while couriers are still paid the
	// full distance price. On by default in this build; DELIVERY_FREE_FOR_ALL=false turns
	// the regular pricing back on.
	FreeForAll bool
	// VenueCouriersOnly: the platform has no couriers of its own. Only venues with their own
	// couriers offer delivery, the courier app gets no orders and no courier fee is accrued.
	VenueCouriersOnly bool
}

func Load() (*Config, error) {
	c := &Config{
		Port: first(env("PORT"), env("SERVER_PORT"), "8081"),

		DBHost:     envOr("DB_HOST", "localhost"),
		DBPort:     envOr("DB_PORT", "5433"),
		DBName:     envOr("DB_NAME", "fang"),
		DBUser:     envOr("DB_USER", "fang"),
		DBPassword: envOr("DB_PASSWORD", "fang"),
		RedisHost:  envOr("REDIS_HOST", "localhost"),
		RedisPort:  envOr("REDIS_PORT", "6380"),

		JWTSecret:       envOr("JWT_SECRET", "dev-only-change-me-dev-only-change-me-32bytes"),
		AccessTokenTTL:  time.Duration(envInt("JWT_ACCESS_TOKEN_TTL_MINUTES", 30)) * time.Minute,
		RefreshTokenTTL: time.Duration(envInt("JWT_REFRESH_TOKEN_TTL_DAYS", 30)) * 24 * time.Hour,

		GoogleClientID: env("GOOGLE_CLIENT_ID"),

		TelegramBotToken:    env("TELEGRAM_BOT_TOKEN"),
		TelegramBotUsername: envOr("TELEGRAM_BOT_USERNAME", "fangapp_bot"),
		OTPTTL:              time.Duration(envInt("OTP_TTL_SECONDS", 180)) * time.Second,

		MobizonAPIKey: env("MOBIZON_API_KEY"),

		WhatsAppVerifyToken:   envOr("WHATSAPP_VERIFY_TOKEN", "my_secret_verify_token_123"),
		WhatsAppAccessToken:   env("WHATSAPP_ACCESS_TOKEN"),
		WhatsAppPhoneNumberID: env("WHATSAPP_PHONE_NUMBER_ID"),
		WhatsAppAPIVersion:    envOr("WHATSAPP_API_VERSION", "v21.0"),
		WhatsAppTemplateName:  env("WHATSAPP_TEMPLATE_NAME"),
		WhatsAppLanguageCode:  envOr("WHATSAPP_LANGUAGE_CODE", "ru"),

		PaymentsWebhookSecret: envOr("PAYMENTS_WEBHOOK_SECRET", "dev-webhook-secret"),
		UploadsDir:            envOr("UPLOADS_DIR", "uploads"),
		PublicBaseURL:         strings.TrimRight(envOr("PUBLIC_BASE_URL", "http://localhost:8081"), "/"),
		PaymentDemoCheckout:   envBool("PAYMENT_DEMO_CHECKOUT", false),

		R2: R2Config{
			Endpoint:        env("R2_ENDPOINT"),
			AccessKeyID:     env("R2_ACCESS_KEY_ID"),
			SecretAccessKey: env("R2_SECRET_ACCESS_KEY"),
			Bucket:          env("R2_BUCKET_NAME"),
			PublicDomain:    env("R2_PUBLIC_DOMAIN"),
			KeyPrefix:       "dishes",
			// Objects are immutable (UUID in the key), so they can be cached for a year.
			CacheControl: "public, max-age=31536000",
		},

		Iiko: IikoConfig{
			BaseURL:         envOr("IIKO_API_BASE_URL", "https://api-ru.iiko.services"),
			DefaultAPILogin: env("IIKO_API_LOGIN"),
			ConnectTimeout:  10 * time.Second,
			ReadTimeout:     30 * time.Second,
			TokenCacheTTL:   50 * time.Minute,
		},

		CourierCommissionPercent: envInt("COURIER_COMMISSION_PERCENT", 10),
		Delivery: DeliveryConfig{
			BaseFare:            envDec("DELIVERY_BASE_FARE", "490"),
			IncludedKm:          envFloat("DELIVERY_INCLUDED_KM", 2),
			PricePerKm:          envDec("DELIVERY_PRICE_PER_KM", "100"),
			MaxKm:               envFloat("DELIVERY_MAX_KM", 25),
			RoadFactor:          envFloat("DELIVERY_ROAD_FACTOR", 1.3),
			DefaultKm:           envFloat("DELIVERY_DEFAULT_KM", 3),
			FreeThreshold:       envDec("DELIVERY_FREE_THRESHOLD", "10000"),
			SmallOrderThreshold: envDec("DELIVERY_SMALL_ORDER_THRESHOLD", "2000"),
			SmallOrderFee:       envDec("DELIVERY_SMALL_ORDER_FEE", "200"),
			FreeForAll:          envBool("DELIVERY_FREE_FOR_ALL", true),
			VenueCouriersOnly:   envBool("DELIVERY_VENUE_COURIERS_ONLY", true),
		},
	}
	if len(c.JWTSecret) < 32 {
		return nil, fmt.Errorf("JWT_SECRET must be at least 32 bytes")
	}
	return c, nil
}

func (c *Config) DatabaseURL() string {
	return fmt.Sprintf("postgres://%s:%s@%s:%s/%s",
		urlEscape(c.DBUser), urlEscape(c.DBPassword), c.DBHost, c.DBPort, c.DBName)
}

func (c *Config) RedisAddr() string { return c.RedisHost + ":" + c.RedisPort }

func env(key string) string { return strings.TrimSpace(os.Getenv(key)) }

func envOr(key, def string) string {
	if v := env(key); v != "" {
		return v
	}
	return def
}

func envInt(key string, def int) int {
	if v, err := strconv.Atoi(env(key)); err == nil {
		return v
	}
	return def
}

func envFloat(key string, def float64) float64 {
	if v, err := strconv.ParseFloat(env(key), 64); err == nil {
		return v
	}
	return def
}

func envBool(key string, def bool) bool {
	if v, err := strconv.ParseBool(env(key)); err == nil {
		return v
	}
	return def
}

func envDec(key, def string) decimal.Decimal {
	if v, err := decimal.NewFromString(env(key)); err == nil {
		return v
	}
	return decimal.RequireFromString(def)
}

func first(values ...string) string {
	for _, v := range values {
		if v != "" {
			return v
		}
	}
	return ""
}

func urlEscape(s string) string {
	r := strings.NewReplacer("%", "%25", "@", "%40", ":", "%3A", "/", "%2F", "?", "%3F", "#", "%23")
	return r.Replace(s)
}
