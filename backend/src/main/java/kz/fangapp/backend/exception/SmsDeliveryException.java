package kz.fangapp.backend.exception;

import org.springframework.http.HttpStatus;

public class SmsDeliveryException extends ApiException {
    public SmsDeliveryException(String message) {
        super(HttpStatus.BAD_GATEWAY, "SMS_DELIVERY_FAILED", message);
    }

    public SmsDeliveryException(String message, Throwable cause) {
        super(HttpStatus.BAD_GATEWAY, "SMS_DELIVERY_FAILED", message, cause);
    }
}
