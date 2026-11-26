package kz.fangapp.backend.exception;

import org.springframework.http.HttpStatus;

public class WhatsAppDeliveryException extends ApiException {
    public WhatsAppDeliveryException(String message) {
        super(HttpStatus.BAD_GATEWAY, "WHATSAPP_DELIVERY_FAILED", message);
    }

    public WhatsAppDeliveryException(String message, Throwable cause) {
        super(HttpStatus.BAD_GATEWAY, "WHATSAPP_DELIVERY_FAILED", message, cause);
    }
}
