package kz.fangapp.backend.iiko.client;

import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import kz.fangapp.backend.exception.BadRequestException;
import kz.fangapp.backend.iiko.config.IikoProperties;
import kz.fangapp.backend.iiko.dto.IikoAuthDtos;
import kz.fangapp.backend.iiko.dto.IikoDictionaryDtos.*;
import kz.fangapp.backend.iiko.dto.IikoMenuDtos.*;
import kz.fangapp.backend.iiko.dto.IikoOrderDtos.*;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.client.RestClient;

@Component
public class IikoClient {

    private static final Logger log = LoggerFactory.getLogger(IikoClient.class);
    private static final String REDIS_TOKEN_PREFIX = "iiko:token:";

    private final IikoProperties properties;
    private final RestClient restClient;
    private final StringRedisTemplate redisTemplate;

    // In-memory fallback if Redis is unavailable or unconfigured
    private final Map<String, LocalCachedToken> localTokenCache = new ConcurrentHashMap<>();

    private record LocalCachedToken(String token, Instant expiresAt) {
        boolean isValid() {
            return Instant.now().isBefore(expiresAt);
        }
    }

    @Autowired
    public IikoClient(IikoProperties properties, @Autowired(required = false) StringRedisTemplate redisTemplate) {
        this.properties = properties;
        this.redisTemplate = redisTemplate;

        JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory();
        requestFactory.setReadTimeout(Duration.ofSeconds(properties.getReadTimeoutSeconds()));

        this.restClient = RestClient.builder()
            .baseUrl(properties.getBaseUrl())
            .requestFactory(requestFactory)
            .defaultHeader(HttpHeaders.CONTENT_TYPE, "application/json")
            .defaultHeader(HttpHeaders.ACCEPT, "application/json")
            .build();
    }

    /**
     * Resolves the effective API login (restaurant-specific or global default).
     */
    public String resolveApiLogin(String customApiLogin) {
        if (StringUtils.hasText(customApiLogin)) {
            return customApiLogin.trim();
        }
        if (StringUtils.hasText(properties.getDefaultApiLogin())) {
            return properties.getDefaultApiLogin().trim();
        }
        throw new BadRequestException("iiko API login is not configured for this restaurant and no default is set");
    }

    /**
     * Retrieves a valid iikoCloud JWT token for the given apiLogin (cached in Redis or local memory).
     */
    public String getAccessToken(String apiLogin) {
        String effectiveLogin = resolveApiLogin(apiLogin);
        String cacheKey = REDIS_TOKEN_PREFIX + effectiveLogin;

        // 1. Try Redis cache
        if (redisTemplate != null) {
            try {
                String cached = redisTemplate.opsForValue().get(cacheKey);
                if (StringUtils.hasText(cached)) {
                    return cached;
                }
            } catch (Exception e) {
                log.warn("Redis error while fetching iiko token, falling back to local cache: {}", e.getMessage());
            }
        }

        // 2. Try in-memory cache
        LocalCachedToken local = localTokenCache.get(effectiveLogin);
        if (local != null && local.isValid()) {
            return local.token();
        }

        // 3. Fetch new token from iiko
        log.info("Requesting new iikoCloud access token for login: {}", maskLogin(effectiveLogin));
        String token = requestTokenFromIiko(effectiveLogin);

        // 4. Store in Redis and local memory
        Duration ttl = Duration.ofMinutes(Math.max(5, properties.getTokenCacheTtlMinutes()));
        if (redisTemplate != null) {
            try {
                redisTemplate.opsForValue().set(cacheKey, token, ttl);
            } catch (Exception e) {
                log.warn("Failed to cache iiko token in Redis: {}", e.getMessage());
            }
        }
        localTokenCache.put(effectiveLogin, new LocalCachedToken(token, Instant.now().plus(ttl)));

        return token;
    }

    private String requestTokenFromIiko(String apiLogin) {
        IikoAuthDtos.TokenRequest request = new IikoAuthDtos.TokenRequest(apiLogin);

        // Try /api/1/access_token first (standard iikoTransport endpoint)
        try {
            IikoAuthDtos.TokenResponse response = restClient.post()
                .uri("/api/1/access_token")
                .body(request)
                .retrieve()
                .onStatus(HttpStatusCode::isError, (req, res) -> {
                    String body = new String(res.getBody().readAllBytes());
                    log.error("Failed to acquire iiko token from /api/1/access_token (HTTP {}): {}", res.getStatusCode(), body);
                    throw new BadRequestException("Failed to acquire iiko access token: " + body);
                })
                .body(IikoAuthDtos.TokenResponse.class);

            if (response != null && StringUtils.hasText(response.token())) {
                return response.token();
            }
        } catch (Exception e) {
            log.warn("/api/1/access_token failed ({}), attempting /api/v2/access_token fallback...", e.getMessage());
            try {
                IikoAuthDtos.TokenResponse response = restClient.post()
                    .uri("/api/v2/access_token")
                    .body(request)
                    .retrieve()
                    .onStatus(HttpStatusCode::isError, (req, res) -> {
                        String body = new String(res.getBody().readAllBytes());
                        throw new BadRequestException("iiko auth error: " + body);
                    })
                    .body(IikoAuthDtos.TokenResponse.class);

                if (response != null && StringUtils.hasText(response.token())) {
                    return response.token();
                }
            } catch (Exception e2) {
                log.error("All iiko token endpoints failed: {}", e2.getMessage());
                throw new BadRequestException("iiko authentication failed: " + e2.getMessage());
            }
        }

        throw new BadRequestException("iiko server returned empty access token");
    }

    /**
     * Fetch all accessible organizations for the given apiLogin.
     */
    public List<OrganizationItem> getOrganizations(String apiLogin) {
        String token = getAccessToken(apiLogin);
        OrganizationsRequest req = OrganizationsRequest.all();

        OrganizationsResponse res = restClient.post()
            .uri("/api/1/organizations")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(OrganizationsResponse.class);

        return res != null && res.organizations() != null ? res.organizations() : List.of();
    }

    /**
     * Fetch terminal groups (POS terminals) for given organizations.
     */
    public List<TerminalGroupOrgItem> getTerminalGroups(String apiLogin, List<String> organizationIds) {
        String token = getAccessToken(apiLogin);
        TerminalGroupsRequest req = new TerminalGroupsRequest(organizationIds, false);

        TerminalGroupsResponse res = restClient.post()
            .uri("/api/1/terminal_groups")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(TerminalGroupsResponse.class);

        return res != null && res.terminalGroups() != null ? res.terminalGroups() : List.of();
    }

    /**
     * Fetch delivery and pickup order types configured in iiko.
     */
    public List<OrderTypeOrgItem> getOrderTypes(String apiLogin, List<String> organizationIds) {
        String token = getAccessToken(apiLogin);
        OrderTypesRequest req = new OrderTypesRequest(organizationIds);

        OrderTypesResponse res = restClient.post()
            .uri("/api/1/deliveries/order_types")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(OrderTypesResponse.class);

        return res != null && res.orderTypes() != null ? res.orderTypes() : List.of();
    }

    /**
     * Fetch payment types configured in iiko (Cash, Card, etc.).
     */
    public List<PaymentTypeItem> getPaymentTypes(String apiLogin, List<String> organizationIds) {
        String token = getAccessToken(apiLogin);
        PaymentTypesRequest req = new PaymentTypesRequest(organizationIds);

        PaymentTypesResponse res = restClient.post()
            .uri("/api/1/payment_types")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(PaymentTypesResponse.class);

        return res != null && res.paymentTypes() != null ? res.paymentTypes() : List.of();
    }

    /**
     * Fetch menu / nomenclature (dishes, groups, categories).
     */
    public NomenclatureResponse getNomenclature(String apiLogin, String organizationId) {
        String token = getAccessToken(apiLogin);
        NomenclatureRequest req = new NomenclatureRequest(organizationId, 0L);

        return restClient.post()
            .uri("/api/1/nomenclature")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(NomenclatureResponse.class);
    }

    /**
     * Create a delivery / pickup order in iiko.
     */
    public CreateDeliveryResponse createDeliveryOrder(String apiLogin, CreateDeliveryRequest request) {
        String token = getAccessToken(apiLogin);

        return restClient.post()
            .uri("/api/1/deliveries/create")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(request)
            .retrieve()
            .onStatus(HttpStatusCode::isError, (req, res) -> {
                String body = new String(res.getBody().readAllBytes());
                log.error("iiko /deliveries/create returned error (HTTP {}): {}", res.getStatusCode(), body);
                throw new BadRequestException("iiko delivery creation failed: " + body);
            })
            .body(CreateDeliveryResponse.class);
    }

    /**
     * Poll / check the execution status of an asynchronous command (like delivery order creation).
     */
    public CommandStatusResponse checkCommandStatus(String apiLogin, String organizationId, String correlationId) {
        String token = getAccessToken(apiLogin);
        CommandStatusRequest req = new CommandStatusRequest(organizationId, correlationId);

        return restClient.post()
            .uri("/api/1/commands/status")
            .header(HttpHeaders.AUTHORIZATION, "Bearer " + token)
            .body(req)
            .retrieve()
            .body(CommandStatusResponse.class);
    }

    private String maskLogin(String login) {
        if (!StringUtils.hasText(login) || login.length() <= 4) {
            return "***";
        }
        return login.substring(0, 2) + "***" + login.substring(login.length() - 2);
    }
}
