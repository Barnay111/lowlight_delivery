package kz.fangapp.backend.ws;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;

@Configuration
@EnableWebSocket
public class WebSocketConfig implements WebSocketConfigurer {

    private final KitchenOrderBroadcastHandler handler;
    private final StaffHandshakeInterceptor interceptor;

    public WebSocketConfig(KitchenOrderBroadcastHandler handler, StaffHandshakeInterceptor interceptor) {
        this.handler = handler;
        this.interceptor = interceptor;
    }

    @Override
    public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
        registry.addHandler(handler, "/ws/staff/orders")
            .addInterceptors(interceptor)
            .setAllowedOriginPatterns("*");
    }
}
