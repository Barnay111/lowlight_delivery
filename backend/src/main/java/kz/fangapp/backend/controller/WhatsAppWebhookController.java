package kz.fangapp.backend.controller;

import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Webhook controller for Meta WhatsApp Cloud API.
 * Handles:
 * 1. GET: Webhook verification challenge (hub.mode, hub.verify_token, hub.challenge).
 * 2. POST: Receiving real-time event notifications (message statuses, incoming messages).
 */
@RestController
@RequestMapping("/api/v1/webhooks/whatsapp")
public class WhatsAppWebhookController {

    private static final Logger log = LoggerFactory.getLogger(WhatsAppWebhookController.class);

    private final String verifyToken;

    public WhatsAppWebhookController(@Value("${mazir.whatsapp.verify-token:}") String verifyToken) {
        this.verifyToken = verifyToken;
    }

    /**
     * Webhook verification endpoint called by Meta when configuring the callback URL in App Dashboard.
     * Meta sends:
     * - hub.mode = "subscribe"
     * - hub.verify_token = the token configured in Meta App Dashboard
     * - hub.challenge = a random verification string
     */
    @GetMapping(produces = MediaType.TEXT_PLAIN_VALUE)
    public ResponseEntity<String> verifyWebhook(
        @RequestParam(name = "hub.mode", required = false) String mode,
        @RequestParam(name = "hub.verify_token", required = false) String token,
        @RequestParam(name = "hub.challenge", required = false) String challenge
    ) {
        log.info("Received WhatsApp webhook verification request: mode={}, token={}", mode, token);

        if ("subscribe".equals(mode) && verifyToken != null && !verifyToken.isBlank() && verifyToken.equals(token)) {
            log.info("WhatsApp webhook verified successfully, responding with challenge");
            return ResponseEntity.ok(challenge);
        }

        log.warn("WhatsApp webhook verification failed: token mismatch or invalid mode (provided: {}, expected: {})", token, verifyToken);
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body("Verification token mismatch");
    }

    /**
     * Webhook notification receiver called by Meta when events occur (e.g. message statuses, incoming messages).
     * Meta requires an immediate 200 OK response within 20 seconds.
     */
    @PostMapping(consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<String> handleWebhookEvent(@RequestBody Map<String, Object> payload) {
        log.info("Received WhatsApp webhook event: {}", payload);
        // Meta requires 200 OK to acknowledge receipt
        return ResponseEntity.ok("EVENT_RECEIVED");
    }
}
