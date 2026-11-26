package kz.fangapp.backend.whatsapp;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonProperty;
import java.util.List;
import java.util.Map;
import kz.fangapp.backend.exception.WhatsAppDeliveryException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/**
 * Client for Meta WhatsApp Cloud API (Graph API).
 * Used for sending OTP verification codes and transactional messages.
 */
@Component
public class WhatsAppClient {

    private static final Logger log = LoggerFactory.getLogger(WhatsAppClient.class);

    private final RestClient restClient;
    private final String accessToken;
    private final String phoneNumberId;
    private final String apiVersion;
    private final String templateName;
    private final String languageCode;

    public WhatsAppClient(
        @Value("${mazir.whatsapp.access-token:}") String accessToken,
        @Value("${mazir.whatsapp.phone-number-id:}") String phoneNumberId,
        @Value("${mazir.whatsapp.api-version:v21.0}") String apiVersion,
        @Value("${mazir.whatsapp.template-name:}") String templateName,
        @Value("${mazir.whatsapp.language-code:ru}") String languageCode
    ) {
        this.accessToken = accessToken;
        this.phoneNumberId = phoneNumberId;
        this.apiVersion = apiVersion;
        this.templateName = templateName;
        this.languageCode = languageCode;
        this.restClient = RestClient.builder()
            .baseUrl("https://graph.facebook.com")
            .build();
    }

    /**
     * Sends an OTP verification code to the given E.164 phone number.
     * If a template name is configured, sends a template message;
     * otherwise sends a standard text message.
     */
    public void sendOtp(String phoneE164, String code) {
        if (accessToken == null || accessToken.isBlank() || phoneNumberId == null || phoneNumberId.isBlank()) {
            throw new WhatsAppDeliveryException("WhatsApp Cloud API is not configured (missing access token or phone number ID)");
        }

        // WhatsApp expects digits only, no leading '+'
        String recipient = phoneE164.replaceAll("[^0-9]", "");
        Object requestBody = (templateName != null && !templateName.isBlank())
            ? buildTemplateRequest(recipient, code)
            : buildTextMessageRequest(recipient, "Mazir кіру коды: " + code);

        String path = "/" + apiVersion + "/" + phoneNumberId + "/messages";

        try {
            log.debug("Sending WhatsApp message to {} via {}", recipient, path);
            Map<?, ?> response = restClient.post()
                .uri(path)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + accessToken)
                .contentType(MediaType.APPLICATION_JSON)
                .body(requestBody)
                .retrieve()
                .body(Map.class);

            log.info("WhatsApp message sent to {}, response: {}", recipient, response);
        } catch (RestClientResponseException e) {
            String errorBody = e.getResponseBodyAsString();
            log.error("WhatsApp API error: HTTP {} - {}", e.getStatusCode(), errorBody);
            throw new WhatsAppDeliveryException("Failed to send WhatsApp message: " + errorBody, e);
        } catch (Exception e) {
            log.error("Unexpected error sending WhatsApp message to {}", recipient, e);
            throw new WhatsAppDeliveryException("Failed to reach WhatsApp Cloud API", e);
        }
    }

    private Object buildTemplateRequest(String recipient, String code) {
        return new TemplateMessageRequest(
            "whatsapp",
            "individual",
            recipient,
            "template",
            new TemplatePayload(
                templateName,
                new Language(languageCode),
                List.of(
                    new Component(
                        "body",
                        List.of(new Parameter("text", code))
                    )
                )
            )
        );
    }

    private Object buildTextMessageRequest(String recipient, String text) {
        return new TextMessageRequest(
            "whatsapp",
            "individual",
            recipient,
            "text",
            new TextPayload(false, text)
        );
    }

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record TextMessageRequest(
        @JsonProperty("messaging_product") String messagingProduct,
        @JsonProperty("recipient_type") String recipientType,
        String to,
        String type,
        TextPayload text
    ) {}

    public record TextPayload(
        @JsonProperty("preview_url") boolean previewUrl,
        String body
    ) {}

    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record TemplateMessageRequest(
        @JsonProperty("messaging_product") String messagingProduct,
        @JsonProperty("recipient_type") String recipientType,
        String to,
        String type,
        TemplatePayload template
    ) {}

    public record TemplatePayload(
        String name,
        Language language,
        List<Component> components
    ) {}

    public record Language(String code) {}

    public record Component(
        String type,
        List<Parameter> parameters
    ) {}

    public record Parameter(
        String type,
        String text
    ) {}
}
