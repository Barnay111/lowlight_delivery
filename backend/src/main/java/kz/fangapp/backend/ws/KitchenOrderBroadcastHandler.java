package kz.fangapp.backend.ws;

import java.io.IOException;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArraySet;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

/**
 * Plain WebSocket (no STOMP) — one open connection per kitchen tablet, scoped to the
 * restaurant it was authenticated for at handshake time (see StaffHandshakeInterceptor).
 * This is the realtime piece the original web app never had: previously nothing could
 * tell a restaurant "a new order just came in" except polling the orders list.
 */
@Component
public class KitchenOrderBroadcastHandler extends TextWebSocketHandler {

    private static final Logger log = LoggerFactory.getLogger(KitchenOrderBroadcastHandler.class);
    public static final String RESTAURANT_ID_ATTR = "restaurantId";

    private final Map<UUID, Set<WebSocketSession>> sessionsByRestaurant = new ConcurrentHashMap<>();

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        UUID restaurantId = (UUID) session.getAttributes().get(RESTAURANT_ID_ATTR);
        sessionsByRestaurant.computeIfAbsent(restaurantId, id -> new CopyOnWriteArraySet<>()).add(session);
        log.info("Kitchen tablet connected for restaurant {} (session {})", restaurantId, session.getId());
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        UUID restaurantId = (UUID) session.getAttributes().get(RESTAURANT_ID_ATTR);
        Set<WebSocketSession> sessions = sessionsByRestaurant.get(restaurantId);
        if (sessions != null) sessions.remove(session);
    }

    public void broadcast(UUID restaurantId, String jsonPayload) {
        Set<WebSocketSession> sessions = sessionsByRestaurant.get(restaurantId);
        if (sessions == null || sessions.isEmpty()) return;
        TextMessage message = new TextMessage(jsonPayload);
        for (WebSocketSession session : sessions) {
            try {
                if (session.isOpen()) session.sendMessage(message);
            } catch (IOException e) {
                log.warn("Failed to send WS message to session {}", session.getId(), e);
            }
        }
    }
}
