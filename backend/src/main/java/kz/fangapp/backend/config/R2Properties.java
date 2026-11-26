package kz.fangapp.backend.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Cloudflare R2 connection settings (see .env.example). R2 speaks the S3 API, so the
 * only unusual bits are the account-scoped endpoint and the separate public r2.dev
 * domain that serves objects to clients — uploads go to {@code endpoint}, reads to
 * {@code publicDomain}.
 */
@ConfigurationProperties(prefix = "mazir.r2")
public record R2Properties(
    String endpoint,
    String accessKeyId,
    String secretAccessKey,
    String bucket,
    String publicDomain,
    String keyPrefix,
    String cacheControl
) {

    /** False when the deployment has no R2 credentials wired up yet. */
    public boolean isConfigured() {
        return notBlank(endpoint) && notBlank(accessKeyId) && notBlank(secretAccessKey) && notBlank(bucket);
    }

    /** Public base URL without a trailing slash, so callers can always append "/key". */
    public String publicBase() {
        if (!notBlank(publicDomain)) return "";
        return publicDomain.endsWith("/") ? publicDomain.substring(0, publicDomain.length() - 1) : publicDomain;
    }

    private static boolean notBlank(String value) {
        return value != null && !value.isBlank();
    }
}
