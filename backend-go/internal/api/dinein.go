package api

import (
	"net/http"
	"strings"
	"unicode/utf8"

	"lowlight/backend/internal/httpx"
	"lowlight/backend/internal/service"
)

// QR menu at the table: the guest page, its API, and table management for the venue.

type tableOrderReq struct{ service.TableOrderRequest }

func (r *tableOrderReq) Validate() []string {
	var c checks
	if c.notBlank("paymentMethod", r.PaymentMethod) {
		c.pattern("paymentMethod", r.PaymentMethod, dineInPaymentRe, `must match "kaspi_pay|halyk_epay"`)
	}
	if r.CustomerName != nil && utf8.RuneCountInString(*r.CustomerName) > 100 {
		c.add("customerName", "size must be between 0 and 100")
	}
	if r.Notes != nil && utf8.RuneCountInString(*r.Notes) > 500 {
		c.add("notes", "size must be between 0 and 500")
	}
	if len(r.Items) == 0 {
		c.add("items", "must not be empty")
	}
	if len(r.Items) > 100 {
		c.add("items", "size must be between 1 and 100")
	}
	for i, it := range r.Items {
		if strings.TrimSpace(it.MenuItemID) == "" {
			c.add("items["+itoa(i)+"].menuItemId", "must not be blank")
		}
		if it.Quantity < 1 || it.Quantity > 50 {
			c.add("items["+itoa(i)+"].quantity", "must be between 1 and 50")
		}
	}
	return c
}

type tableUpsertReq struct{ service.TableUpsertRequest }

func (r *tableUpsertReq) Validate() []string {
	var c checks
	if c.notBlank("tableNumber", r.TableNumber) && utf8.RuneCountInString(strings.TrimSpace(r.TableNumber)) > 32 {
		c.add("tableNumber", "size must be between 1 and 32")
	}
	if r.Capacity != nil && (*r.Capacity < 1 || *r.Capacity > 100) {
		c.add("capacity", "must be between 1 and 100")
	}
	return c
}

// tablePage serves the single-page guest menu; the page reads its token from the URL.
func (a *API) tablePage(w http.ResponseWriter, r *http.Request) error {
	h := w.Header()
	h.Set("Content-Type", "text/html; charset=utf-8")
	h.Set("Cache-Control", "no-cache")
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("Referrer-Policy", "no-referrer") // the URL carries the table token
	_, err := w.Write(a.tablePageHTML)
	return err
}

func (a *API) tableMenu(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.TableMenu(r.Context(), r.PathValue("token"))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) createTableOrder(w http.ResponseWriter, r *http.Request) error {
	var req tableOrderReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateTableOrder(r.Context(), userID(r), r.PathValue("token"), req.TableOrderRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) demoPay(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.DemoPay(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffTables(w http.ResponseWriter, r *http.Request) error {
	resp, err := a.svc.StaffTables(r.Context(), userID(r))
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffCreateTable(w http.ResponseWriter, r *http.Request) error {
	var req tableUpsertReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.CreateTable(r.Context(), userID(r), req.TableUpsertRequest)
	return respond(w, http.StatusCreated, resp, err)
}

func (a *API) staffUpdateTable(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var req tableUpsertReq
	if err := httpx.Decode(r, &req); err != nil {
		return err
	}
	resp, err := a.svc.UpdateTable(r.Context(), userID(r), id, req.TableUpsertRequest)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffRotateTableQR(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	resp, err := a.svc.RotateTableQR(r.Context(), userID(r), id)
	return respond(w, http.StatusOK, resp, err)
}

func (a *API) staffDeleteTable(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if err := a.svc.DeleteTable(r.Context(), userID(r), id); err != nil {
		return err
	}
	return noContent(w)
}
