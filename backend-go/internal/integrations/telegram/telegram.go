// Package telegram is a thin client for the subset of the Telegram Bot API the backend
// needs (sending OTP/welcome messages, long-polling for contact shares) plus the poller
// that links phone numbers to chat ids.
package telegram

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/url"
	"strconv"
	"time"
)

type Client struct {
	base string
	http *http.Client
}

func NewClient(botToken string) *Client {
	return &Client{
		base: "https://api.telegram.org/bot" + botToken,
		http: &http.Client{Timeout: 60 * time.Second},
	}
}

type KeyboardButton struct {
	Text           string `json:"text"`
	RequestContact bool   `json:"request_contact"`
}

type ReplyKeyboardMarkup struct {
	Keyboard        [][]KeyboardButton `json:"keyboard"`
	OneTimeKeyboard bool               `json:"one_time_keyboard"`
	ResizeKeyboard  bool               `json:"resize_keyboard"`
}

func (c *Client) SendMessage(ctx context.Context, chatID int64, text string, replyMarkup any) error {
	body, _ := json.Marshal(map[string]any{"chat_id": chatID, "text": text, "reply_markup": replyMarkup})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, c.base+"/sendMessage", bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	resp, err := c.http.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		msg, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
		return fmt.Errorf("telegram sendMessage: HTTP %d: %s", resp.StatusCode, msg)
	}
	return nil
}

type Update struct {
	UpdateID int64    `json:"update_id"`
	Message  *Message `json:"message"`
}

type Message struct {
	Chat *struct {
		ID int64 `json:"id"`
	} `json:"chat"`
	Text    string `json:"text"`
	Contact *struct {
		PhoneNumber string `json:"phone_number"`
	} `json:"contact"`
}

// GetUpdates long-polls for updates newer than offset, blocking up to timeout server-side.
func (c *Client) GetUpdates(ctx context.Context, offset int64, timeoutSeconds int) ([]Update, error) {
	q := url.Values{"offset": {strconv.FormatInt(offset, 10)}, "timeout": {strconv.Itoa(timeoutSeconds)}}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.base+"/getUpdates?"+q.Encode(), nil)
	if err != nil {
		return nil, err
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		return nil, fmt.Errorf("telegram getUpdates: HTTP %d", resp.StatusCode)
	}
	var out struct {
		OK     bool     `json:"ok"`
		Result []Update `json:"result"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&out); err != nil {
		return nil, err
	}
	return out.Result, nil
}

// Linker stores "this phone receives codes in this chat".
type Linker interface {
	LinkTelegram(ctx context.Context, phone string, chatID int64) error
}

const sharePhoneButton = "📱 Нөмірді бөлісу"

// Poll runs the bot side of Telegram OTP login until ctx is cancelled: on a shared contact
// it links the phone number to the chat. Long polling needs no public HTTPS endpoint; with
// several backend instances this must move to a webhook so only one consumer drains updates.
func Poll(ctx context.Context, client *Client, linker Linker) {
	var offset int64
	for ctx.Err() == nil {
		updates, err := client.GetUpdates(ctx, offset, 30)
		if err != nil {
			if ctx.Err() != nil {
				return
			}
			slog.Warn("Telegram getUpdates failed, retrying shortly", "err", err)
			select {
			case <-ctx.Done():
				return
			case <-time.After(5 * time.Second):
			}
			continue
		}
		for _, u := range updates {
			offset = u.UpdateID + 1
			if err := handle(ctx, client, linker, u); err != nil {
				slog.Warn("Failed to handle Telegram update", "updateId", u.UpdateID, "err", err)
			}
		}
	}
}

func handle(ctx context.Context, client *Client, linker Linker, u Update) error {
	m := u.Message
	if m == nil || m.Chat == nil {
		return nil
	}
	chatID := m.Chat.ID
	if m.Contact != nil && m.Contact.PhoneNumber != "" {
		if err := linker.LinkTelegram(ctx, m.Contact.PhoneNumber, chatID); err != nil {
			return err
		}
		return client.SendMessage(ctx, chatID, "✅ Нөміріңіз сәтті байланыстырылды! Енді кіру кодтары осында келеді.", nil)
	}
	if m.Text == "/start" {
		keyboard := ReplyKeyboardMarkup{
			Keyboard:        [][]KeyboardButton{{{Text: sharePhoneButton, RequestContact: true}}},
			OneTimeKeyboard: true,
			ResizeKeyboard:  true,
		}
		return client.SendMessage(ctx, chatID,
			"Mazir қызметіне қош келдіңіз! 🛵\nКіру кодтарын осы жерден тегін алу үшін төмендегі батырманы басып, нөміріңізбен бөлісіңіз.",
			keyboard)
	}
	return nil
}
