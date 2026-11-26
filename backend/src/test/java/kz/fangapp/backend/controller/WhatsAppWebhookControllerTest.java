package kz.fangapp.backend.controller;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

class WhatsAppWebhookControllerTest {

    private static final String VERIFY_TOKEN = "test_verify_token_123";
    private WhatsAppWebhookController controller;

    @BeforeEach
    void setUp() {
        controller = new WhatsAppWebhookController(VERIFY_TOKEN);
    }

    @Test
    void verifyWebhook_success() {
        ResponseEntity<String> response = controller.verifyWebhook("subscribe", VERIFY_TOKEN, "challenge_code_999");
        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals("challenge_code_999", response.getBody());
    }

    @Test
    void verifyWebhook_wrongToken_returnsForbidden() {
        ResponseEntity<String> response = controller.verifyWebhook("subscribe", "wrong_token", "challenge_code_999");
        assertEquals(HttpStatus.FORBIDDEN, response.getStatusCode());
        assertEquals("Verification token mismatch", response.getBody());
    }

    @Test
    void verifyWebhook_wrongMode_returnsForbidden() {
        ResponseEntity<String> response = controller.verifyWebhook("unsubscribe", VERIFY_TOKEN, "challenge_code_999");
        assertEquals(HttpStatus.FORBIDDEN, response.getStatusCode());
    }

    @Test
    void verifyWebhook_nullParams_returnsForbidden() {
        ResponseEntity<String> response = controller.verifyWebhook(null, null, null);
        assertEquals(HttpStatus.FORBIDDEN, response.getStatusCode());
    }

    @Test
    void handleWebhookEvent_returnsEventReceived() {
        ResponseEntity<String> response = controller.handleWebhookEvent(Map.of("object", "whatsapp_business_account"));
        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals("EVENT_RECEIVED", response.getBody());
    }
}
