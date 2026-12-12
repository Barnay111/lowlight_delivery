// Package api wires HTTP routes to the service layer.
package api

import (
	"crypto/subtle"
	"encoding/json"
	"io"
	"io/fs"
	"log/slog"
	"net/http"
	"strings"

	"github.com/google/uuid"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/httpx"
	"lowlight/backend/internal/integrations/storage"
	"lowlight/backend/internal/service"
	"lowlight/backend/internal/ws"
)

type API struct {
	svc                 *service.Service
	hub                 *ws.Hub
	storage             *storage.Store
	webhookSecret       string
	whatsAppVerifyToken string
	tablePageHTML       []byte
}

type Options struct {
	Service             *service.Service
	Hub                 *ws.Hub
	Storage             *storage.Store
	CatalogFiles        fs.FS // static venue/dish photos served at /catalog/
	UploadsDir          string
	WebhookSecret       string
	WhatsAppVerifyToken string
	TablePageHTML       []byte // guest menu opened from a table's QR code
}

// handlerFunc returns an error instead of writing one; errors become the JSON error body.
type handlerFunc func(w http.ResponseWriter, r *http.Request) error

func (h handlerFunc) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if err := h(w, r); err != nil {
		httpx.Error(w, r, err)
	}
}

func NewRouter(o Options) http.Handler {
	a := &API{svc: o.Service, hub: o.Hub, storage: o.Storage, webhookSecret: o.WebhookSecret,
		whatsAppVerifyToken: o.WhatsAppVerifyToken, tablePageHTML: o.TablePageHTML}
	mux := http.NewServeMux()

	public := func(pattern string, h handlerFunc) { mux.Handle(pattern, h) }
	authed := func(pattern string, h handlerFunc) { mux.Handle(pattern, requireUser(h)) }
	courier := func(pattern string, h handlerFunc) { mux.Handle(pattern, requireRole("courier", h)) }

	// Health
	public("GET /actuator/health", func(w http.ResponseWriter, r *http.Request) error {
		httpx.JSON(w, http.StatusOK, map[string]string{"status": "UP"})
		return nil
	})
	public("GET /actuator/info", func(w http.ResponseWriter, r *http.Request) error {
		httpx.JSON(w, http.StatusOK, map[string]any{})
		return nil
	})

	// Auth
	public("POST /api/v1/auth/register", a.register)
	public("POST /api/v1/auth/login", a.login)
	public("POST /api/v1/auth/google", a.google)
	public("POST /api/v1/auth/otp/send", a.sendOTP)
	public("POST /api/v1/auth/otp/verify", a.verifyOTP)
	public("POST /api/v1/auth/guest", a.guest)
	public("POST /api/v1/auth/refresh", a.refresh)
	authed("POST /api/v1/auth/logout", a.logout)

	// Public catalog
	public("GET /api/v1/catalog", a.catalog)
	public("GET /api/v1/restaurants", a.listRestaurants)
	public("GET /api/v1/restaurants/{id}", a.restaurantDetail)
	public("GET /api/v1/restaurants/{id}/tables", a.tables)
	public("GET /api/v1/categories", a.categories)
	public("GET /api/v1/menu-items/popular", a.popularItems)
	public("POST /api/v1/delivery/quote", a.quote)

	// Client
	authed("GET /api/v1/profile", a.profile)
	authed("PUT /api/v1/profile", a.updateProfile)
	authed("DELETE /api/v1/profile", a.deleteProfile)
	authed("GET /api/v1/favorites", a.favorites)
	authed("POST /api/v1/favorites/toggle", a.toggleFavorite)
	authed("POST /api/v1/orders", a.createOrder)
	authed("GET /api/v1/orders", a.listOrders)
	authed("GET /api/v1/orders/{id}", a.orderDetail)
	authed("POST /api/v1/group-orders", a.createGroupOrder)
	authed("GET /api/v1/group-orders/{id}", a.groupOrder)
	authed("PUT /api/v1/group-orders/{id}/items", a.upsertGroupItem)
	authed("POST /api/v1/group-orders/{id}/complete", a.completeGroupOrder)
	authed("POST /api/v1/reservations", a.createReservation)
	authed("GET /api/v1/reservations", a.listReservations)
	authed("GET /api/v1/reservations/{id}", a.reservationDetail)
	authed("GET /api/v1/loyalty/balances", a.loyaltyBalances)
	authed("POST /api/v1/restaurants/onboarding", a.onboard)
	authed("PATCH /api/v1/admin/restaurants/{id}/moderation", a.moderate)

	// QR menu at the table (guest page + API; a guest JWT from /auth/guest is enough to order)
	public("GET /t/{token}", a.tablePage)
	public("GET /api/v1/qr/{token}", a.tableMenu)
	authed("POST /api/v1/qr/{token}/orders", a.createTableOrder)
	authed("POST /api/v1/qr/orders/{id}/demo-pay", a.demoPay)

	// Payments & webhooks
	public("POST /api/v1/payments/webhook", a.paymentWebhook)
	public("GET /api/v1/webhooks/whatsapp", a.whatsAppVerify)
	public("POST /api/v1/webhooks/whatsapp", a.whatsAppEvent)

	// Venue staff
	authed("GET /api/v1/staff/restaurant", a.staffRestaurant)
	authed("PATCH /api/v1/staff/restaurant/open", a.staffSetOpen)
	authed("PATCH /api/v1/staff/restaurant/own-couriers", a.staffSetOwnCouriers)
	authed("GET /api/v1/staff/menu-items", a.staffMenuItems)
	authed("POST /api/v1/staff/menu-items", a.staffCreateMenuItem)
	authed("PUT /api/v1/staff/menu-items/{id}", a.staffUpdateMenuItem)
	authed("DELETE /api/v1/staff/menu-items/{id}", a.staffDeleteMenuItem)
	authed("GET /api/v1/staff/categories", a.staffCategories)
	authed("POST /api/v1/staff/categories", a.staffCreateCategory)
	authed("PUT /api/v1/staff/categories/{id}", a.staffUpdateCategory)
	authed("DELETE /api/v1/staff/categories/{id}", a.staffDeleteCategory)
	authed("GET /api/v1/staff/working-hours", a.staffWorkingHours)
	authed("PUT /api/v1/staff/working-hours", a.staffSetWorkingHours)
	authed("GET /api/v1/staff/orders", a.staffOrders)
	authed("GET /api/v1/staff/orders/analytics/today", a.staffAnalytics)
	authed("PATCH /api/v1/staff/orders/{id}/status", a.staffOrderStatus)
	authed("GET /api/v1/staff/tables", a.staffTables)
	authed("POST /api/v1/staff/tables", a.staffCreateTable)
	authed("PUT /api/v1/staff/tables/{id}", a.staffUpdateTable)
	authed("DELETE /api/v1/staff/tables/{id}", a.staffDeleteTable)
	authed("POST /api/v1/staff/tables/{id}/rotate-qr", a.staffRotateTableQR)
	authed("GET /api/v1/staff/loyalty/program", a.loyaltyProgram)
	authed("PUT /api/v1/staff/loyalty/program", a.upsertLoyaltyProgram)
	authed("POST /api/v1/staff/upload", a.upload)
	authed("GET /api/v1/staff/iiko/settings", a.iikoSettings)
	authed("PUT /api/v1/staff/iiko/settings", a.updateIikoSettings)
	authed("POST /api/v1/staff/iiko/test-connection", a.iikoTestConnection)
	authed("GET /api/v1/staff/iiko/terminal-groups", a.iikoTerminalGroups)
	authed("GET /api/v1/staff/iiko/order-types", a.iikoOrderTypes)
	authed("GET /api/v1/staff/iiko/payment-types", a.iikoPaymentTypes)
	authed("POST /api/v1/staff/iiko/sync-menu", a.iikoSyncMenu)
	authed("POST /api/v1/staff/iiko/orders/{id}/retry", a.iikoRetryOrder)
	authed("GET /api/v1/staff/iiko/orders/{id}/status", a.iikoOrderStatus)
	authed("GET /ws/staff/orders", a.kitchenSocket)

	// Courier app (POST for shift too: Android's HttpURLConnection cannot send PATCH)
	courier("GET /api/v1/courier/me", a.courierMe)
	courier("PATCH /api/v1/courier/me/shift", a.courierShift)
	courier("POST /api/v1/courier/me/shift", a.courierShift)
	courier("PUT /api/v1/courier/me/location", a.courierLocation)
	courier("GET /api/v1/courier/orders/available", a.courierAvailable)
	courier("GET /api/v1/courier/orders/active", a.courierActive)
	courier("POST /api/v1/courier/orders/{id}/accept", a.courierAccept)
	courier("POST /api/v1/courier/orders/{id}/pickup", a.courierPickUp)
	courier("POST /api/v1/courier/orders/{id}/deliver", a.courierDeliver)
	courier("POST /api/v1/courier/orders/{id}/release", a.courierRelease)
	courier("GET /api/v1/courier/earnings", a.courierEarnings)

	// Static files
	mux.Handle("GET /catalog/", http.StripPrefix("/catalog/", http.FileServerFS(o.CatalogFiles)))
	mux.Handle("GET /uploads/", http.StripPrefix("/uploads/", http.FileServer(noDirListing{http.Dir(o.UploadsDir)})))

	return httpx.Logging(httpx.CORS(a.authenticate(mux)))
}

// --- Authentication ------------------------------------------------------------------------------

// authenticate reads the JWT from "Authorization: Bearer" (or ?access_token= for WebSocket
// clients that cannot set headers). An invalid token simply leaves the request anonymous.
func (a *API) authenticate(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		token := ""
		if h := r.Header.Get("Authorization"); strings.HasPrefix(h, "Bearer ") {
			token = h[len("Bearer "):]
		} else if t := r.URL.Query().Get("access_token"); t != "" {
			token = t
		}
		if token != "" {
			if p, err := a.svc.ParseAccessToken(token); err == nil {
				r = r.WithContext(httpx.WithPrincipal(r.Context(), p))
			} else {
				slog.Debug("Rejected invalid access token", "err", err)
			}
		}
		next.ServeHTTP(w, r)
	})
}

func requireUser(h handlerFunc) http.Handler {
	return handlerFunc(func(w http.ResponseWriter, r *http.Request) error {
		if httpx.User(r) == nil {
			return apperr.Unauthorized()
		}
		return h(w, r)
	})
}

func requireRole(role string, h handlerFunc) http.Handler {
	return handlerFunc(func(w http.ResponseWriter, r *http.Request) error {
		p := httpx.User(r)
		if p == nil {
			return apperr.Unauthorized()
		}
		if !strings.EqualFold(p.Role, role) {
			return apperr.Forbidden("Access denied")
		}
		return h(w, r)
	})
}

func userID(r *http.Request) uuid.UUID { return httpx.User(r).ID }

type noDirListing struct{ fs http.FileSystem }

func (n noDirListing) Open(name string) (http.File, error) {
	f, err := n.fs.Open(name)
	if err != nil {
		return nil, err
	}
	if st, err := f.Stat(); err == nil && st.IsDir() {
		f.Close()
		return nil, fs.ErrNotExist
	}
	return f, nil
}

// --- Small helpers -------------------------------------------------------------------------------

func ok(w http.ResponseWriter, body any) error {
	httpx.JSON(w, http.StatusOK, body)
	return nil
}

func created(w http.ResponseWriter, body any) error {
	httpx.JSON(w, http.StatusCreated, body)
	return nil
}

func noContent(w http.ResponseWriter) error {
	httpx.NoContent(w)
	return nil
}

// respond writes body with status unless err is set.
func respond(w http.ResponseWriter, status int, body any, err error) error {
	if err != nil {
		return err
	}
	httpx.JSON(w, status, body)
	return nil
}

func optionalQuery(r *http.Request, name string) *string {
	if !r.URL.Query().Has(name) {
		return nil
	}
	v := r.URL.Query().Get(name)
	return &v
}

// --- Auth ----------------------------------------------------------------------------------------

func (a *API) register(w http.ResponseWriter, r *http.Request) error {
	var req registerReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.Register(r.Context(), req.RegisterRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) login(w http.ResponseWriter, r *http.Request) error {
	var req loginReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.Login(r.Context(), req.Email, req.Password)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) google(w http.ResponseWriter, r *http.Request) error {
	var req googleReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.LoginWithGoogle(r.Context(), req.IDToken)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) sendOTP(w http.ResponseWriter, r *http.Request) error {
	var req otpSendReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	if err := a.svc.SendPhoneOTP(r.Context(), req.Phone, req.Channel); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) verifyOTP(w http.ResponseWriter, r *http.Request) error {
	var req otpVerifyReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.VerifyPhoneOTP(r.Context(), req.Phone, req.Code)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) guest(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.ContinueAsGuest(r.Context())
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) refresh(w http.ResponseWriter, r *http.Request) error {
	var req refreshReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.Refresh(r.Context(), req.RefreshToken)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) logout(w http.ResponseWriter, r *http.Request) error {
	if err := a.svc.Logout(r.Context(), userID(r)); err != nil {
		return err
	}
	return noContent(w)
}

// --- Catalog & restaurants -----------------------------------------------------------------------

func (a *API) catalog(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.Catalog(r.Context())
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) listRestaurants(w http.ResponseWriter, r *http.Request) error {
	q := r.URL.Query()
	query, city, tag, sortBy := q.Get("query"), q.Get("city"), q.Get("tag"), q.Get("sort")
	if strings.TrimSpace(query+city+tag+sortBy) == "" {
		resp, err := a.svc.TopRestaurants(r.Context())
		return respond(w, http.StatusOK, resp, err)
	}
	resp, err := a.svc.SearchRestaurants(r.Context(), query, city, tag, sortBy)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) restaurantDetail(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.RestaurantDetail(r.Context(), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) tables(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.Tables(r.Context(), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) categories(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.GlobalCategories(r.Context())
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) popularItems(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.PopularItems(r.Context())
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) quote(w http.ResponseWriter, r *http.Request) error {
	var req quoteReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.Quote(r.Context(), req.CafeID, req.DeliveryQuoteRequest)
	return respond(w, http.StatusOK, resp, err)
}

// --- Profile & favorites -------------------------------------------------------------------------

func (a *API) profile(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.Profile(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) updateProfile(w http.ResponseWriter, r *http.Request) error {
	var req service.UpdateProfileRequest
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateProfile(r.Context(), userID(r), req)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) deleteProfile(w http.ResponseWriter, r *http.Request) error {
	if err := a.svc.DeleteAccount(r.Context(), userID(r)); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) favorites(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.Favorites(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) toggleFavorite(w http.ResponseWriter, r *http.Request) error {
	var req cafeIDReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	cafeID, err := httpx.ParseUUID("cafeId", req.CafeID)
	if err != nil {
		return err
	}
	isFavorite, err := a.svc.ToggleFavorite(r.Context(), userID(r), cafeID)
	return respond(w, http.StatusOK, map[string]bool{"isFavorite": isFavorite}, err)
}

// --- Orders --------------------------------------------------------------------------------------

func (a *API) createOrder(w http.ResponseWriter, r *http.Request) error {
	var req createOrderReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateOrder(r.Context(), userID(r), req.CreateOrderRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) listOrders(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.UserOrders(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) orderDetail(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.UserOrder(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) createGroupOrder(w http.ResponseWriter, r *http.Request) error {
	var req cafeIDReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateGroupOrder(r.Context(), userID(r), req.CafeID)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) groupOrder(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.GroupOrder(r.Context(), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) upsertGroupItem(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req groupItemReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpsertGroupOrderItem(r.Context(), id, userID(r), req.UpsertGroupOrderItemRequest)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) completeGroupOrder(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req completeGroupReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CompleteGroupOrder(r.Context(), userID(r), id, req.CompleteGroupOrderRequest)
	return respond(w, http.StatusOK, resp, err)
}

// --- Reservations, loyalty, onboarding ----------------------------------------------------------

func (a *API) createReservation(w http.ResponseWriter, r *http.Request) error {
	var req reservationReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateReservation(r.Context(), userID(r), req.CreateReservationRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) listReservations(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.UserReservations(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) reservationDetail(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.UserReservation(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) loyaltyBalances(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.LoyaltyBalances(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) loyaltyProgram(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.LoyaltyProgram(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) upsertLoyaltyProgram(w http.ResponseWriter, r *http.Request) error {
	var req loyaltyProgramReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpsertLoyaltyProgram(r.Context(), userID(r), req.LoyaltyProgramUpsertRequest)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) onboard(w http.ResponseWriter, r *http.Request) error {
	var req onboardReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.SubmitRestaurant(r.Context(), userID(r), req.OnboardRestaurantRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) moderate(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req moderationReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.DecideModeration(r.Context(), httpx.User(r).Role, id, req.Status)
	return respond(w, http.StatusOK, resp, err)
}

// --- Payments & webhooks ------------------------------------------------------------------------

// paymentWebhook stands in for a provider's server-to-server callback; a real Kaspi/Halyk
// integration would verify a signature instead of a shared-secret header.
func (a *API) paymentWebhook(w http.ResponseWriter, r *http.Request) error {
	provided := r.Header.Get("X-Webhook-Secret")
	if subtle.ConstantTimeCompare([]byte(provided), []byte(a.webhookSecret)) != 1 {
		return apperr.Forbidden("Invalid webhook secret")
	}
	var req paymentWebhookReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	orderID, err := httpx.ParseUUID("orderId", req.OrderID)
	if err != nil {
		return err
	}
	resp, err := a.svc.ConfirmPayment(r.Context(), orderID, req.Status)
	return respond(w, http.StatusOK, resp, err)
}

// whatsAppVerify answers Meta's webhook verification challenge.
func (a *API) whatsAppVerify(w http.ResponseWriter, r *http.Request) error {
	q := r.URL.Query()
	w.Header().Set("Content-Type", "text/plain;charset=UTF-8")
	if q.Get("hub.mode") == "subscribe" && a.whatsAppVerifyToken != "" && q.Get("hub.verify_token") == a.whatsAppVerifyToken {
		slog.Info("WhatsApp webhook verified successfully")
		w.WriteHeader(http.StatusOK)
		_, _ = io.WriteString(w, q.Get("hub.challenge"))
		return nil
	}
	slog.Warn("WhatsApp webhook verification failed")
	w.WriteHeader(http.StatusForbidden)
	_, _ = io.WriteString(w, "Verification token mismatch")
	return nil
}

// whatsAppEvent acknowledges Meta's event notifications (they require a quick 200).
func (a *API) whatsAppEvent(w http.ResponseWriter, r *http.Request) error {
	var payload map[string]any
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<20)).Decode(&payload); err != nil {
		return apperr.BadRequest("Malformed JSON request")
	}
	slog.Info("Received WhatsApp webhook event", "payload", payload)
	w.Header().Set("Content-Type", "text/plain;charset=UTF-8")
	_, _ = io.WriteString(w, "EVENT_RECEIVED")
	return nil
}

// --- Staff ---------------------------------------------------------------------------------------

func (a *API) staffRestaurant(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.MyRestaurant(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffSetOpen(w http.ResponseWriter, r *http.Request) error {
	var req struct {
		Open bool `json:"open"`
	}
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.SetOpen(r.Context(), userID(r), req.Open)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffSetOwnCouriers(w http.ResponseWriter, r *http.Request) error {
	var req struct {
		OwnCouriers bool `json:"ownCouriers"`
	}
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.SetOwnCouriers(r.Context(), userID(r), req.OwnCouriers)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffMenuItems(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.StaffMenuItems(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffCreateMenuItem(w http.ResponseWriter, r *http.Request) error {
	var req menuItemReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateMenuItem(r.Context(), userID(r), req.MenuItemUpsertRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) staffUpdateMenuItem(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req menuItemReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateMenuItem(r.Context(), userID(r), id, req.MenuItemUpsertRequest)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffDeleteMenuItem(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if err := a.svc.DeleteMenuItem(r.Context(), userID(r), id); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) staffCategories(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.StaffCategories(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffCreateCategory(w http.ResponseWriter, r *http.Request) error {
	var req service.CategoryUpsertRequest
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateCategory(r.Context(), userID(r), req)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) staffUpdateCategory(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req service.CategoryUpsertRequest
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateCategory(r.Context(), userID(r), id, req)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffDeleteCategory(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if err := a.svc.DeleteCategory(r.Context(), userID(r), id); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) staffWorkingHours(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.StaffWorkingHours(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffSetWorkingHours(w http.ResponseWriter, r *http.Request) error {
	var req []service.WorkingHoursEntry
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.SetWorkingHours(r.Context(), userID(r), req)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffOrders(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.IncomingOrders(r.Context(), userID(r), r.URL.Query().Get("status"))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffAnalytics(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.TodayAnalytics(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffOrderStatus(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req orderStatusReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateOrderStatus(r.Context(), userID(r), id, req.Status)
	return respond(w, http.StatusOK, resp, err)
}

const maxUploadBytes = 10 << 20

var allowedImageTypes = map[string]bool{"image/jpeg": true, "image/png": true, "image/webp": true}

// upload converts a dish photo to three WebP renditions on R2. Any signed-in user may call
// it, but the key is only useful in an ownership-checked staff menu-item request.
func (a *API) upload(w http.ResponseWriter, r *http.Request) error {
	r.Body = http.MaxBytesReader(w, r.Body, maxUploadBytes+(2<<20))
	if err := r.ParseMultipartForm(maxUploadBytes); err != nil {
		return apperr.Conflict("File too large (max 10MB)")
	}
	file, header, err := r.FormFile("file")
	if err != nil {
		return apperr.BadRequest("Required part 'file' is not present")
	}
	defer file.Close()
	if header.Size == 0 {
		return apperr.Conflict("Empty file")
	}
	if header.Size > maxUploadBytes {
		return apperr.Conflict("File too large (max 10MB)")
	}
	contentType := header.Header.Get("Content-Type")
	if !allowedImageTypes[contentType] {
		return apperr.Conflict("Only JPEG/PNG/WebP images are allowed")
	}
	data, err := io.ReadAll(file)
	if err != nil {
		return err
	}
	key, variants, err := a.storage.StoreImage(r.Context(), data, contentType)
	if err != nil {
		return err
	}
	return ok(w, map[string]any{"imageKey": key, "image": variants})
}

// kitchenSocket opens a kitchen tablet's WebSocket; only a venue owner may connect.
func (a *API) kitchenSocket(w http.ResponseWriter, r *http.Request) error {
	restaurantID, err := a.svc.FindStaffRestaurant(r.Context(), userID(r))
	if err != nil {
		return err
	}
	if restaurantID == nil {
		return apperr.Forbidden("You don't manage any restaurant")
	}
	a.hub.Serve(w, r, *restaurantID)
	return nil
}

// --- iiko ----------------------------------------------------------------------------------------

func (a *API) iikoSettings(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.IikoSettings(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) updateIikoSettings(w http.ResponseWriter, r *http.Request) error {
	var req service.IikoSettings
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateIikoSettings(r.Context(), userID(r), req)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoTestConnection(w http.ResponseWriter, r *http.Request) error {
	var req struct {
		APILogin *string `json:"apiLogin"`
	}
	if r.ContentLength != 0 {
		_ = json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req) // body is optional
	}
	resp, err := a.svc.IikoTestConnection(r.Context(), userID(r), req.APILogin)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoTerminalGroups(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.IikoTerminalGroups(r.Context(), userID(r), optionalQuery(r, "organizationId"))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoOrderTypes(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.IikoOrderTypes(r.Context(), userID(r), optionalQuery(r, "organizationId"))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoPaymentTypes(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.IikoPaymentTypes(r.Context(), userID(r), optionalQuery(r, "organizationId"))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoSyncMenu(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.SyncIikoMenu(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoRetryOrder(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.RetryIikoOrder(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) iikoOrderStatus(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.IikoOrderStatus(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

// --- Courier -------------------------------------------------------------------------------------

func (a *API) courierMe(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.CourierMe(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierShift(w http.ResponseWriter, r *http.Request) error {
	var req struct {
		OnShift bool `json:"onShift"`
	}
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.SetShift(r.Context(), userID(r), req.OnShift)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierLocation(w http.ResponseWriter, r *http.Request) error {
	var req locationReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	if err := a.svc.UpdateCourierLocation(r.Context(), userID(r), *req.Latitude, *req.Longitude); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) courierAvailable(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.AvailableOrders(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierActive(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.ActiveOrders(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierAccept(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.AcceptOrder(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierPickUp(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.PickUpOrder(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierDeliver(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.DeliverOrder(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) courierRelease(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if err := a.svc.ReleaseOrder(r.Context(), userID(r), id); err != nil {
		return err
	}
	return noContent(w)
}

func (a *API) courierEarnings(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.CourierEarnings(r.Context(), userID(r), r.URL.Query().Get("period"))
	return respond(w, http.StatusOK, resp, err)
}
