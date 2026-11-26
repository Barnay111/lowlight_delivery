package kz.fangapp.backend.security;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import kz.fangapp.backend.exception.InvalidTokenException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/**
 * Verifies Google Sign-In ID tokens via Google's tokeninfo endpoint. Google itself checks the
 * RS256 signature, issuer and expiry; we only need to additionally pin the audience to our
 * OAuth client so a token minted for a different app can't be replayed against this backend.
 */
@Service
public class GoogleTokenVerifier {

    private final RestClient restClient = RestClient.create("https://oauth2.googleapis.com");
    private final String expectedAudience;

    public GoogleTokenVerifier(@Value("${mazir.google.client-id}") String expectedAudience) {
        this.expectedAudience = expectedAudience;
    }

    public record GooglePayload(String sub, String email, boolean emailVerified, String name) {}

    public GooglePayload verify(String idToken) {
        TokenInfo info;
        try {
            info = restClient.get()
                .uri("/tokeninfo?id_token={idToken}", idToken)
                .retrieve()
                .body(TokenInfo.class);
        } catch (RestClientException e) {
            throw new InvalidTokenException("Invalid Google ID token", e);
        }
        if (info == null || info.sub == null) {
            throw new InvalidTokenException("Invalid Google ID token");
        }
        if (!expectedAudience.equals(info.aud)) {
            throw new InvalidTokenException("Google ID token was issued for a different client");
        }
        return new GooglePayload(info.sub, info.email, "true".equals(info.emailVerified), info.name);
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    private record TokenInfo(
        String sub,
        String aud,
        String email,
        @JsonProperty("email_verified") String emailVerified,
        String name
    ) {}
}
