package kz.fangapp.backend.ws;

import java.util.Map;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.security.AuthenticatedUser;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;

/**
 * Runs after Spring Security's filter chain (JwtAuthFilter already populated the
 * SecurityContext from the same Authorization header a normal REST call would use —
 * the WS handshake is still a plain HTTP GET as far as the servlet filter chain is
 * concerned). Rejects the upgrade outright if the caller isn't an approved restaurant's
 * owner, so an ordinary customer JWT can never open a kitchen socket.
 */
@Component
public class StaffHandshakeInterceptor implements HandshakeInterceptor {

    private final RestaurantRepository restaurantRepository;

    public StaffHandshakeInterceptor(RestaurantRepository restaurantRepository) {
        this.restaurantRepository = restaurantRepository;
    }

    @Override
    public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler, Map<String, Object> attributes) {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof AuthenticatedUser user)) {
            response.setStatusCode(org.springframework.http.HttpStatus.UNAUTHORIZED);
            return false;
        }

        return restaurantRepository.findFirstByOwnerId(user.id())
            .map(restaurant -> {
                attributes.put(KitchenOrderBroadcastHandler.RESTAURANT_ID_ATTR, restaurant.getId());
                return true;
            })
            .orElseGet(() -> {
                response.setStatusCode(org.springframework.http.HttpStatus.FORBIDDEN);
                return false;
            });
    }

    @Override
    public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response, WebSocketHandler wsHandler, Exception exception) {
    }
}
