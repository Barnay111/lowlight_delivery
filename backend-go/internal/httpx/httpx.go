// Package httpx has the HTTP plumbing shared by every handler: JSON in/out, the error
// body, the authenticated principal and the middleware chain.
package httpx

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"

	"lowlight/backend/internal/apperr"
)

// ErrorResponse is the error body every failing endpoint returns.
type ErrorResponse struct {
	Timestamp time.Time `json:"timestamp"`
	Status    int       `json:"status"`
	Code      string    `json:"code"`
	Message   string    `json:"message"`
	Details   []string  `json:"details"`
}

func JSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		slog.Warn("write response", "err", err)
	}
}

func NoContent(w http.ResponseWriter) { w.WriteHeader(http.StatusNoContent) }

func Error(w http.ResponseWriter, r *http.Request, err error) {
	var apiErr *apperr.Error
	if !errors.As(err, &apiErr) {
		slog.Error("unhandled error", "method", r.Method, "path", r.URL.Path, "err", err)
		apiErr = apperr.New(http.StatusInternalServerError, "INTERNAL_ERROR", "Something went wrong")
	} else {
		slog.Warn("API exception", "code", apiErr.Code, "message", apiErr.Message)
	}
	details := apiErr.Details
	if details == nil {
		details = []string{}
	}
	JSON(w, apiErr.Status, ErrorResponse{
		Timestamp: time.Now().UTC(),
		Status:    apiErr.Status,
		Code:      apiErr.Code,
		Message:   apiErr.Message,
		Details:   details,
	})
}

// Validatable request bodies list their field errors ("field: message").
type Validatable interface {
	Validate() []string
}

// Decode reads a JSON body into dst and runs its validation, if any.
func Decode(r *http.Request, dst any) error {
	body, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil {
		return apperr.BadRequest("Could not read request body")
	}
	if len(strings.TrimSpace(string(body))) == 0 {
		return apperr.BadRequest("Request body is required")
	}
	if err := json.Unmarshal(body, dst); err != nil {
		return apperr.BadRequest("Malformed JSON request: %s", err.Error())
	}
	if v, ok := dst.(Validatable); ok {
		if details := v.Validate(); len(details) > 0 {
			return apperr.Validation(details)
		}
	}
	return nil
}

// PathUUID parses a {name} path segment as a UUID.
func PathUUID(r *http.Request, name string) (uuid.UUID, error) {
	id, err := uuid.Parse(r.PathValue(name))
	if err != nil {
		return uuid.Nil, apperr.BadRequest("Invalid %s: %s", name, r.PathValue(name))
	}
	return id, nil
}

// ParseUUID parses an id sent in a request body.
func ParseUUID(field, value string) (uuid.UUID, error) {
	id, err := uuid.Parse(strings.TrimSpace(value))
	if err != nil {
		return uuid.Nil, apperr.BadRequest("Invalid %s: %s", field, value)
	}
	return id, nil
}

// --- Authenticated principal ------------------------------------------------------------

// Principal is taken straight from the JWT claims — no database lookup per request.
type Principal struct {
	ID        uuid.UUID
	Email     string
	Role      string
	Anonymous bool
}

type principalKey struct{}

func WithPrincipal(ctx context.Context, p *Principal) context.Context {
	return context.WithValue(ctx, principalKey{}, p)
}

// User returns the caller, or nil for an anonymous request.
func User(r *http.Request) *Principal {
	p, _ := r.Context().Value(principalKey{}).(*Principal)
	return p
}
