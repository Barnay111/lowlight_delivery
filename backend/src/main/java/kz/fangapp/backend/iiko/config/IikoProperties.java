package kz.fangapp.backend.iiko.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Configuration;

@Configuration
@ConfigurationProperties(prefix = "fang.iiko")
@Getter
@Setter
public class IikoProperties {
    /** Base URL of iikoCloud API (e.g. https://api-ru.iiko.services) */
    private String baseUrl = "https://api-ru.iiko.services";

    /** Default API login for fallback or shared organization account */
    private String defaultApiLogin = "";

    /** HTTP connection timeout in seconds */
    private int connectTimeoutSeconds = 10;

    /** HTTP read timeout in seconds */
    private int readTimeoutSeconds = 30;

    /** JWT token cache TTL in minutes (iiko token expires after ~60 min) */
    private int tokenCacheTtlMinutes = 50;
}
