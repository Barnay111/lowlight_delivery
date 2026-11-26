package kz.fangapp.backend.whatsapp;

import kz.fangapp.backend.exception.WhatsAppDeliveryException;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class WhatsAppClientTest {

    @Test
    void sendOtp_throwsExceptionWhenNotConfigured() {
        WhatsAppClient client = new WhatsAppClient("", "", "v21.0", "", "ru");

        WhatsAppDeliveryException exception = assertThrows(
            WhatsAppDeliveryException.class,
            () -> client.sendOtp("+77071234567", "1234")
        );

        assertTrue(exception.getMessage().contains("WhatsApp Cloud API is not configured"));
    }

    @Test
    void sendOtp_throwsExceptionWhenTokenMissing() {
        WhatsAppClient client = new WhatsAppClient(null, "123456789", "v21.0", "", "ru");

        assertThrows(
            WhatsAppDeliveryException.class,
            () -> client.sendOtp("+77071234567", "1234")
        );
    }
}
