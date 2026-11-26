package kz.fangapp.backend.sms;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import java.util.List;
import java.util.Map;
import kz.fangapp.backend.exception.SmsDeliveryException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/** Sends SMS via api.mobizon.kz — the SMS fallback channel for OTP login (Telegram is the
 * free primary channel; see TelegramClient). apiKey rides in the query string (matches every
 * other Mobizon call in this codebase); recipient/text go in the POST body instead of query
 * params — shorter URLs, and the OTP text doesn't end up sitting in access/proxy logs verbatim. */
@Component
public class MobizonSmsClient {

    private final RestClient restClient = RestClient.create("https://api.mobizon.kz/service");
    private final String apiKey;

    public MobizonSmsClient(@Value("${mazir.mobizon.api-key}") String apiKey) {
        this.apiKey = apiKey;
    }

    /** @return Mobizon's messageId for the sent message, usable with {@link #getSmsStatus}. */
    public String sendSms(String phoneE164, String text) {
        // Mobizon expects the recipient as digits only, no leading "+".
        String recipient = phoneE164.startsWith("+") ? phoneE164.substring(1) : phoneE164;

        MultiValueMap<String, String> body = new LinkedMultiValueMap<>();
        body.add("recipient", recipient);
        body.add("text", text);

        SendResponse response;
        try {
            response = restClient.post()
                .uri(uriBuilder -> uriBuilder.path("/message/sendsmsmessage")
                    .queryParam("apiKey", apiKey)
                    .build())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(body)
                .retrieve()
                .body(SendResponse.class);
        } catch (RestClientException e) {
            throw new SmsDeliveryException("Failed to reach Mobizon SMS gateway", e);
        }

        if (response == null || response.code() != 0) {
            // `message` alone is a generic "some field failed validation" — the actionable
            // detail (which field, why) lives in `data`, e.g. {"recipient":["no route to
            // this destination"]} or {"from":["sender name not found"]}.
            String message = response != null ? response.message() : "no response";
            String detail = response != null && response.data() != null ? response.data().toString() : "";
            throw new SmsDeliveryException("Mobizon rejected the SMS: " + message + " " + detail);
        }
        return (String) response.data().get("messageId");
    }

    /** Delivery status for previously-sent messages — not part of the OTP flow (which only
     * needs send/verify), but useful for ops/debugging when a send succeeds but never arrives. */
    public List<SmsStatus> getSmsStatus(List<String> messageIds) {
        // Mobizon's PHP-style API expects array params as ids[0]=x&ids[1]=y, not ids[]=x&ids[]=y.
        MultiValueMap<String, String> body = new LinkedMultiValueMap<>();
        for (int i = 0; i < messageIds.size(); i++) {
            body.add("ids[" + i + "]", messageIds.get(i));
        }

        StatusResponse response;
        try {
            response = restClient.post()
                .uri(uriBuilder -> uriBuilder.path("/message/getsmsstatus")
                    .queryParam("apiKey", apiKey)
                    .build())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(body)
                .retrieve()
                .body(StatusResponse.class);
        } catch (RestClientException e) {
            throw new SmsDeliveryException("Failed to reach Mobizon SMS gateway", e);
        }

        if (response == null || response.code() != 0 || response.data() == null) {
            String message = response != null ? response.message() : "no response";
            throw new SmsDeliveryException("Mobizon rejected the status check: " + message);
        }
        return response.data();
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record SendResponse(int code, String message, Map<String, Object> data) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record StatusResponse(int code, String message, List<SmsStatus> data) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record SmsStatus(String id, String status, @JsonProperty("statusDescription") String statusDescription) {}
}
