package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import java.util.UUID;
import kz.fangapp.backend.dto.order.OrderResponse;
import kz.fangapp.backend.dto.payment.PaymentWebhookRequest;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.service.OrderService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Stands in for a real payment provider's server-to-server webhook. A real Kaspi/Halyk
 * integration would verify a cryptographic signature instead of a shared-secret header —
 * this is the stub-appropriate equivalent, not production-grade webhook security.
 */
@RestController
@RequestMapping("/api/v1/payments")
public class PaymentWebhookController {

    private final OrderService orderService;
    private final String webhookSecret;

    public PaymentWebhookController(OrderService orderService, @Value("${mazir.payments.webhook-secret}") String webhookSecret) {
        this.orderService = orderService;
        this.webhookSecret = webhookSecret;
    }

    @PostMapping("/webhook")
    public OrderResponse webhook(@RequestHeader("X-Webhook-Secret") String providedSecret, @Valid @RequestBody PaymentWebhookRequest request) {
        if (!webhookSecret.equals(providedSecret)) {
            throw new ForbiddenException("Invalid webhook secret");
        }
        String paymentStatus = "paid".equals(request.status()) ? "paid" : "failed";
        return orderService.confirmPayment(UUID.fromString(request.orderId()), paymentStatus);
    }
}
