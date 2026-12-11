// Package whatsapp sends OTP codes through the Meta WhatsApp Cloud API (Graph API).
package whatsapp

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"log/slog"
	"net/http"
	"regexp"
	"time"

	"lowlight/backend/internal/apperr"
)

type Config struct {
	AccessToken, PhoneNumberID, APIVersion, TemplateName, LanguageCode string
}

type Client struct {
	cfg  Config
	http *http.Client
}

func NewClient(cfg Config) *Client {
	return &Client{cfg: cfg, http: &http.Client{Timeout: 15 * time.Second}}
}

var nonDigits = regexp.MustCompile(`[^0-9]`)

// SendOTP sends a template message when a template is configured, otherwise plain text.
func (c *Client) SendOTP(ctx context.Context, phoneE164, code string) error {
	if c.cfg.AccessToken == "" || c.cfg.PhoneNumberID == "" {
		return apperr.WhatsAppDelivery("WhatsApp Cloud API is not configured (missing access token or phone number ID)", nil)
	}
	recipient := nonDigits.ReplaceAllString(phoneE164, "")
	var body any
	if c.cfg.TemplateName != "" {
		body = map[string]any{
			"messaging_product": "whatsapp",
			"recipient_type":    "individual",
			"to":                recipient,
			"type":              "template",
			"template": map[string]any{
				"name":     c.cfg.TemplateName,
				"language": map[string]string{"code": c.cfg.LanguageCode},
				"components": []any{map[string]any{
					"type":       "body",
					"parameters": []any{map[string]string{"type": "text", "text": code}},
				}},
			},
		}
	} else {
		body = map[string]any{
			"messaging_product": "whatsapp",
			"recipient_type":    "individual",
			"to":                recipient,
			"type":              "text",
			"text":              map[string]any{"preview_url": false, "body": "Mazir кіру коды: " + code},
		}
	}
	payload, _ := json.Marshal(body)
	endpoint := "https://graph.facebook.com/" + c.cfg.APIVersion + "/" + c.cfg.PhoneNumberID + "/messages"
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+c.cfg.AccessToken)
	req.Header.Set("Content-Type", "application/json")
	resp, err := c.http.Do(req)
	if err != nil {
		slog.Error("Unexpected error sending WhatsApp message", "to", recipient, "err", err)
		return apperr.WhatsAppDelivery("Failed to reach WhatsApp Cloud API", err)
	}
	defer resp.Body.Close()
	respBody, _ := io.ReadAll(io.LimitReader(resp.Body, 16<<10))
	if resp.StatusCode >= 300 {
		slog.Error("WhatsApp API error", "status", resp.StatusCode, "body", string(respBody))
		return apperr.WhatsAppDelivery("Failed to send WhatsApp message: "+string(respBody), nil)
	}
	slog.Info("WhatsApp message sent", "to", recipient)
	return nil
}
