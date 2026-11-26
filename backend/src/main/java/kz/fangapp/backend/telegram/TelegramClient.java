package kz.fangapp.backend.telegram;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

/** Thin wrapper over the subset of the Telegram Bot HTTP API mazir-backend needs: sending
 * OTP/welcome messages and long-polling for updates (contact shares) from @mazirappp_bot. */
@Component
public class TelegramClient {

    private final RestClient restClient;

    public TelegramClient(@Value("${mazir.telegram.bot-token}") String botToken) {
        this.restClient = RestClient.create("https://api.telegram.org/bot" + botToken);
    }

    public void sendMessage(long chatId, String text) {
        sendMessage(chatId, text, null);
    }

    public void sendMessage(long chatId, String text, Object replyMarkup) {
        restClient.post()
            .uri("/sendMessage")
            .contentType(MediaType.APPLICATION_JSON)
            .body(new SendMessageRequest(chatId, text, replyMarkup))
            .retrieve()
            .toBodilessEntity();
    }

    /** Long-polls for updates newer than {@code offset}, blocking up to {@code timeoutSeconds}
     * server-side while waiting — the caller should call this in a loop from a background thread. */
    public UpdatesResponse getUpdates(long offset, int timeoutSeconds) {
        return restClient.get()
            .uri(uriBuilder -> uriBuilder.path("/getUpdates")
                .queryParam("offset", offset)
                .queryParam("timeout", timeoutSeconds)
                .build())
            .retrieve()
            .body(UpdatesResponse.class);
    }

    public record SendMessageRequest(
        @JsonProperty("chat_id") long chatId,
        String text,
        @JsonProperty("reply_markup") Object replyMarkup
    ) {}

    public record ReplyKeyboardMarkup(
        List<List<KeyboardButton>> keyboard,
        @JsonProperty("one_time_keyboard") boolean oneTimeKeyboard,
        @JsonProperty("resize_keyboard") boolean resizeKeyboard
    ) {}

    public record KeyboardButton(String text, @JsonProperty("request_contact") boolean requestContact) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record UpdatesResponse(boolean ok, List<Update> result) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Update(@JsonProperty("update_id") long updateId, Message message) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Message(Chat chat, String text, Contact contact) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Chat(long id) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Contact(@JsonProperty("phone_number") String phoneNumber) {}
}
