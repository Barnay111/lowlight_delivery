// Package ws is the kitchen-tablet WebSocket: one plain (no STOMP) connection per tablet,
// scoped to the restaurant it authenticated for, receiving {"type","order"} JSON messages.
package ws

import (
	"context"
	"log/slog"
	"net/http"
	"sync"
	"time"

	"github.com/coder/websocket"
	"github.com/google/uuid"
)

type Hub struct {
	mu       sync.RWMutex
	sessions map[uuid.UUID]map[*session]struct{}
}

type session struct {
	conn *websocket.Conn
	send chan []byte
}

func NewHub() *Hub { return &Hub{sessions: map[uuid.UUID]map[*session]struct{}{}} }

// Serve upgrades the request and keeps the socket open until the client leaves.
func (h *Hub) Serve(w http.ResponseWriter, r *http.Request, restaurantID uuid.UUID) {
	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{InsecureSkipVerify: true})
	if err != nil {
		slog.Warn("websocket upgrade failed", "err", err)
		return
	}
	s := &session{conn: conn, send: make(chan []byte, 32)}
	h.add(restaurantID, s)
	slog.Info("Kitchen tablet connected", "restaurantId", restaurantID)
	defer func() {
		h.remove(restaurantID, s)
		conn.CloseNow()
	}()

	ctx := conn.CloseRead(context.Background()) // tablets only listen; reads just handle pings/close
	for {
		select {
		case <-ctx.Done():
			return
		case msg := <-s.send:
			wctx, cancel := context.WithTimeout(ctx, 10*time.Second)
			err := conn.Write(wctx, websocket.MessageText, msg)
			cancel()
			if err != nil {
				slog.Warn("Failed to send WS message", "restaurantId", restaurantID, "err", err)
				return
			}
		}
	}
}

func (h *Hub) add(id uuid.UUID, s *session) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.sessions[id] == nil {
		h.sessions[id] = map[*session]struct{}{}
	}
	h.sessions[id][s] = struct{}{}
}

func (h *Hub) remove(id uuid.UUID, s *session) {
	h.mu.Lock()
	defer h.mu.Unlock()
	delete(h.sessions[id], s)
	if len(h.sessions[id]) == 0 {
		delete(h.sessions, id)
	}
}

// Broadcast queues payload for every tablet of the restaurant; a tablet that cannot keep
// up drops the message rather than blocking the request that triggered it.
func (h *Hub) Broadcast(restaurantID uuid.UUID, payload []byte) {
	h.mu.RLock()
	defer h.mu.RUnlock()
	for s := range h.sessions[restaurantID] {
		select {
		case s.send <- payload:
		default:
			slog.Warn("WS send buffer full, dropping message", "restaurantId", restaurantID)
		}
	}
}
