// Package mobizon sends SMS via api.mobizon.kz — the SMS channel for OTP login. The apiKey
// rides in the query string; recipient/text go in the POST body so the OTP text does not end
// up in access/proxy logs.
package mobizon

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"lowlight/backend/internal/apperr"
)

type Client struct {
	apiKey string
	http   *http.Client
}

func NewClient(apiKey string) *Client {
	return &Client{apiKey: apiKey, http: &http.Client{Timeout: 15 * time.Second}}
}

// SendSMS returns Mobizon's messageId for the sent message.
func (c *Client) SendSMS(ctx context.Context, phoneE164, text string) (string, error) {
	form := url.Values{
		"recipient": {strings.TrimPrefix(phoneE164, "+")}, // digits only, no leading "+"
		"text":      {text},
	}
	endpoint := "https://api.mobizon.kz/service/message/sendsmsmessage?apiKey=" + url.QueryEscape(c.apiKey)
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := c.http.Do(req)
	if err != nil {
		return "", apperr.SMSDelivery("Failed to reach Mobizon SMS gateway", err)
	}
	defer resp.Body.Close()
	var out struct {
		Code    int             `json:"code"`
		Message string          `json:"message"`
		Data    json.RawMessage `json:"data"`
	}
	if resp.StatusCode >= 300 {
		return "", apperr.SMSDelivery(fmt.Sprintf("Failed to reach Mobizon SMS gateway (HTTP %d)", resp.StatusCode), nil)
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return "", apperr.SMSDelivery("Mobizon rejected the SMS: no response", err)
	}
	if out.Code != 0 {
		// `message` alone is generic; the actionable detail (which field, why) lives in `data`.
		return "", apperr.SMSDelivery(fmt.Sprintf("Mobizon rejected the SMS: %s %s", out.Message, string(out.Data)), nil)
	}
	var data struct {
		MessageID any `json:"messageId"`
	}
	_ = json.Unmarshal(out.Data, &data)
	return fmt.Sprint(data.MessageID), nil
}
