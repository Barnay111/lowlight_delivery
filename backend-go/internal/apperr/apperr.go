// Package apperr holds the API errors that map to a status code and a machine-readable
// code in the JSON error body ({timestamp, status, code, message, details}).
package apperr

import (
	"fmt"
	"net/http"
)

type Error struct {
	Status  int
	Code    string
	Message string
	Details []string
	Cause   error
}

func (e *Error) Error() string { return e.Message }
func (e *Error) Unwrap() error { return e.Cause }

func New(status int, code, format string, args ...any) *Error {
	return &Error{Status: status, Code: code, Message: fmt.Sprintf(format, args...)}
}

func BadRequest(format string, args ...any) *Error {
	return New(http.StatusBadRequest, "BAD_REQUEST", format, args...)
}

func NotFound(format string, args ...any) *Error {
	return New(http.StatusNotFound, "NOT_FOUND", format, args...)
}

func Conflict(format string, args ...any) *Error {
	return New(http.StatusConflict, "CONFLICT", format, args...)
}

func Forbidden(format string, args ...any) *Error {
	return New(http.StatusForbidden, "FORBIDDEN", format, args...)
}

func BadCredentials(msg string) *Error {
	return New(http.StatusUnauthorized, "BAD_CREDENTIALS", "%s", msg)
}

func InvalidToken(msg string) *Error {
	return New(http.StatusUnauthorized, "INVALID_TOKEN", "%s", msg)
}

func Unauthorized() *Error {
	return New(http.StatusUnauthorized, "UNAUTHORIZED", "Authentication required")
}

// TelegramNotLinked: the iOS client checks code == "TELEGRAM_NOT_LINKED" to show an
// "open the bot" prompt instead of a generic error.
func TelegramNotLinked(msg string) *Error {
	return New(http.StatusNotFound, "TELEGRAM_NOT_LINKED", "%s", msg)
}

func SMSDelivery(msg string, cause error) *Error {
	e := New(http.StatusBadGateway, "SMS_DELIVERY_FAILED", "%s", msg)
	e.Cause = cause
	return e
}

func WhatsAppDelivery(msg string, cause error) *Error {
	e := New(http.StatusBadGateway, "WHATSAPP_DELIVERY_FAILED", "%s", msg)
	e.Cause = cause
	return e
}

func Validation(details []string) *Error {
	return &Error{Status: http.StatusBadRequest, Code: "VALIDATION_ERROR", Message: "Request validation failed", Details: details}
}
