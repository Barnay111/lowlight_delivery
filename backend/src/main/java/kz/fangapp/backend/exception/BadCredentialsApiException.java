package kz.fangapp.backend.exception;

import org.springframework.http.HttpStatus;

public class BadCredentialsApiException extends ApiException {
    public BadCredentialsApiException(String message) {
        super(HttpStatus.UNAUTHORIZED, "BAD_CREDENTIALS", message);
    }
}
