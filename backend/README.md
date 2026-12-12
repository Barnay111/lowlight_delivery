# 🍽️ FangApp Backend

Standalone REST API backend for the **FangApp** food ordering, kitchen display (KDS), and restaurant management platform.

---

## 🛠️ Tech Stack
- **Framework:** Spring Boot 3.3.x (Java 21)
- **Database:** PostgreSQL 16 (with Flyway automatic schema migrations V1-V27)
- **Cache & Sessions:** Redis 7 (OTP codes, token blacklist, rate limiting)
- **Security:** Spring Security with stateless JWT + Refresh Token
- **Real-time:** WebSockets for Kitchen Display System (KDS) order broadcasting
- **Auth Integrations:** 
  - Phone OTP via Telegram Bot (`@fangappp_bot`)
  - Phone OTP via Mobizon SMS
  - Phone OTP via Meta WhatsApp Cloud API
  - Google OAuth 2.0 Sign-In
- **Storage:** Cloudflare R2 (S3-compatible) & Local file fallback for dish photos
- **Payments:** Halyk Bank Epay & Kaspi Pay stub providers

---

## 🗄️ Lowlight catalog (venues, menus, categories)

All catalog data lives in PostgreSQL 16 — the iOS/Android apps contain none of it.

- Database image: `db/Dockerfile` (`lowlight-postgres:16`), started by `docker compose up -d --build`
  together with Redis and the backend (compose project `lowlight`, Postgres on host port 5434).
- Schema + data: Flyway migrations `V35__app_catalog_fields.sql` (fields the apps need) and
  `V36__seed_app_catalog.sql` (8 home categories, 39 venues, 391 dishes). Add or change venues and
  menus with new migrations (or directly in the DB); the apps pick it up on next launch.
- Photos: `src/main/resources/static/catalog/*`, served at `/catalog/<file>`.
- API for the apps: `GET /api/v1/catalog` (public) — categories and every venue (rows with
  `restaurants.app_key`) with its menu sections and dishes.
- Apps call `http://localhost:8081` (iOS simulator) / `http://10.0.2.2:8081` (Android emulator).

## 🚀 Deployment & Running

### 1. Run with Docker Compose (Recommended for local / VPS)
```bash
# 1. Copy environment template and configure secrets
cp .env.example .env
nano .env

# 2. Launch database, Redis and backend
docker compose up -d --build
```
The backend will be available at `http://localhost:8081`.
Health check endpoint: `http://localhost:8081/actuator/health`.

### 2. Cloud Deployment (Railway / Render / Coolify)
1. Link this repository (`Barnay111/fangapp-backend`).
2. Add a **PostgreSQL** database and a **Redis** instance.
3. Configure environment variables (see table below).
4. Build using the provided `Dockerfile` (or buildpack `eclipse-temurin:25`).
5. Exposed port: `8081` (or map `$PORT`).

---

## ⚙️ Environment Variables Reference

| Variable | Description | Default / Example |
| :--- | :--- | :--- |
| `PORT` / `SERVER_PORT` | Server listening port | `8081` |
| `DB_HOST` | PostgreSQL Host | `localhost` |
| `DB_PORT` | PostgreSQL Port | `5433` (Docker: `5432`) |
| `DB_NAME` | PostgreSQL Database name | `fang` |
| `DB_USER` | PostgreSQL Username | `fang` |
| `DB_PASSWORD` | PostgreSQL Password | (secure password) |
| `REDIS_HOST` | Redis Host | `localhost` |
| `REDIS_PORT` | Redis Port | `6380` (Docker: `6379`) |
| `JWT_SECRET` | Secret key for signing JWTs (32+ chars) | (random 32+ bytes) |
| `GOOGLE_CLIENT_ID` | Google OAuth Client ID for iOS/Android | `<client-id>.apps.googleusercontent.com` |
| `TELEGRAM_BOT_TOKEN` | Telegram Bot token for OTP | `123456:ABC-DEF...` |
| `TELEGRAM_BOT_USERNAME` | Telegram Bot username | `fangappp_bot` |
| `MOBIZON_API_KEY` | Mobizon SMS API key | `kz...` |
| `WHATSAPP_VERIFY_TOKEN` | Meta WhatsApp webhook verify token | `my_secret_verify_token_123` |
| `WHATSAPP_ACCESS_TOKEN` | Meta WhatsApp Cloud API access token | `EAAG...` |
| `WHATSAPP_PHONE_NUMBER_ID` | WhatsApp Business Phone Number ID | `1029384756` |
| `WHATSAPP_TEMPLATE_NAME` | WhatsApp OTP Template name | `otp_auth` |
| `WHATSAPP_LANGUAGE_CODE` | WhatsApp Template language | `ru` / `kk` |
| `R2_ENDPOINT` | Cloudflare R2 S3 Endpoint | `https://<id>.r2.cloudflarestorage.com` |
| `R2_ACCESS_KEY_ID` | Cloudflare R2 Access Key | (access key) |
| `R2_SECRET_ACCESS_KEY` | Cloudflare R2 Secret Key | (secret key) |
| `R2_BUCKET_NAME` | Cloudflare R2 Bucket | `fang-media` |
| `R2_PUBLIC_DOMAIN` | Cloudflare R2 Public URL | `https://pub-<id>.r2.dev` |

---

## 📦 Project Structure
```
.
├── src/main/java/kz/fangapp/backend/
│   ├── controller/      # REST API endpoints (Auth, Restaurant, Order, Staff, WhatsApp Webhook)
│   ├── dto/             # Request & Response DTOs
│   ├── entity/          # JPA Entities (Restaurant, MenuItem, Order, Client, etc.)
│   ├── repository/      # Spring Data JPA Repositories
│   ├── service/         # Business logic layer
│   ├── security/        # JWT Filter, Token Verifiers, UserDetails
│   ├── telegram/        # Telegram Bot OTP poller and sender
│   ├── whatsapp/        # WhatsApp Cloud API client
│   ├── sms/             # Mobizon SMS client
│   └── ws/              # WebSocket KDS handler
├── src/main/resources/
│   ├── db/migration/    # Flyway SQL migrations (V1 to V27)
│   └── application.yml  # Main application configuration
├── Dockerfile           # Multi-stage production container build
├── docker-compose.yml   # Compose setup with Postgres, Redis & backend
└── pom.xml              # Maven dependencies & build definitions
```
