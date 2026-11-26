package kz.fangapp.backend.exception;

import org.springframework.http.HttpStatus;

/** Thrown when OTP is requested for a phone that hasn't shared its contact with the bot yet.
 * The iOS client checks {@code code == "TELEGRAM_NOT_LINKED"} to show a "open the bot" prompt
 * instead of a generic error. */
public class TelegramNotLinkedException extends ApiException {
    public TelegramNotLinkedException(String message) {
        super(HttpStatus.NOT_FOUND, "TELEGRAM_NOT_LINKED", message);
    }
}
