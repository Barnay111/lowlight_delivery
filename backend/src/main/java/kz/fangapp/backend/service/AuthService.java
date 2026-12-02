package kz.fangapp.backend.service;

import java.security.SecureRandom;
import java.time.Duration;
import java.util.UUID;
import kz.fangapp.backend.domain.Client;
import kz.fangapp.backend.dto.auth.AuthResponse;
import kz.fangapp.backend.dto.auth.LoginRequest;
import kz.fangapp.backend.dto.auth.RegisterRequest;
import kz.fangapp.backend.exception.BadCredentialsApiException;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.exception.TelegramNotLinkedException;
import kz.fangapp.backend.repository.ClientRepository;
import kz.fangapp.backend.security.GoogleTokenVerifier;
import kz.fangapp.backend.security.JwtService;
import kz.fangapp.backend.security.RefreshTokenService;
import kz.fangapp.backend.sms.MobizonSmsClient;
import kz.fangapp.backend.telegram.TelegramClient;
import kz.fangapp.backend.whatsapp.WhatsAppClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthService {

    private static final SecureRandom RANDOM = new SecureRandom();

    private final ClientRepository clientRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final RefreshTokenService refreshTokenService;
    private final GoogleTokenVerifier googleTokenVerifier;
    private final TelegramClient telegramClient;
    private final MobizonSmsClient smsClient;
    private final WhatsAppClient whatsAppClient;
    private final StringRedisTemplate redisTemplate;
    private final Duration otpTtl;

    public AuthService(
        ClientRepository clientRepository,
        PasswordEncoder passwordEncoder,
        JwtService jwtService,
        RefreshTokenService refreshTokenService,
        GoogleTokenVerifier googleTokenVerifier,
        TelegramClient telegramClient,
        MobizonSmsClient smsClient,
        WhatsAppClient whatsAppClient,
        StringRedisTemplate redisTemplate,
        @Value("${mazir.telegram.otp-ttl-seconds}") long otpTtlSeconds
    ) {
        this.clientRepository = clientRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.refreshTokenService = refreshTokenService;
        this.googleTokenVerifier = googleTokenVerifier;
        this.telegramClient = telegramClient;
        this.smsClient = smsClient;
        this.whatsAppClient = whatsAppClient;
        this.redisTemplate = redisTemplate;
        this.otpTtl = Duration.ofSeconds(otpTtlSeconds);
    }

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        if (clientRepository.existsByEmail(request.email())) {
            throw new ConflictException("An account with this email already exists");
        }
        Client client = Client.builder()
            .email(request.email())
            .passwordHash(passwordEncoder.encode(request.password()))
            .fullName(request.fullName())
            .consentVersion(request.consentVersion())
            .consentAcceptedAt(java.time.Instant.now())
            .anonymous(false)
            .role("client")
            .build();
        clientRepository.save(client);
        return issueTokens(client);
    }

    public AuthResponse login(LoginRequest request) {
        Client client = clientRepository.findByEmail(request.email())
            .orElseThrow(() -> new BadCredentialsApiException("Invalid email or password"));

        if (client.getPasswordHash() == null || !passwordEncoder.matches(request.password(), client.getPasswordHash())) {
            throw new BadCredentialsApiException("Invalid email or password");
        }
        return issueTokens(client);
    }

    /** Finds-or-creates a client from a verified Google ID token. An existing email/password
     * account with a matching, Google-verified email is linked rather than duplicated. */
    @Transactional
    public AuthResponse loginWithGoogle(String idToken) {
        GoogleTokenVerifier.GooglePayload payload = googleTokenVerifier.verify(idToken);

        Client client = clientRepository.findByGoogleSub(payload.sub()).orElse(null);
        if (client == null && payload.emailVerified() && payload.email() != null) {
            client = clientRepository.findByEmail(payload.email()).orElse(null);
            if (client != null) {
                client.setGoogleSub(payload.sub());
            }
        }
        if (client == null) {
            client = Client.builder()
                .email(payload.email())
                .googleSub(payload.sub())
                .fullName(payload.name())
                .anonymous(false)
                .role("client")
                .build();
        }
        clientRepository.save(client);
        return issueTokens(client);
    }

    /** Sends a 4-digit login code via the chosen channel. Telegram requires the phone to have
     * already shared its contact with @mazirappp_bot (see TelegramBotPoller); SMS has no such
     * prerequisite and find-or-creates the Client on the fly, same as Google/guest sign-in.
     * The code is only persisted after a successful send, so a delivery failure never leaves
     * a code on record that the user was never actually given. */
    public void sendPhoneOtp(String phone, String channel) {
        String code = generateOtp();
        if ("sms".equals(channel)) {
            findOrCreateByPhone(phone);
            smsClient.sendSms(phone, "Mazir кіру коды: " + code);
        } else if ("whatsapp".equals(channel)) {
            findOrCreateByPhone(phone);
            whatsAppClient.sendOtp(phone, code);
        } else {
            Client client = clientRepository.findByPhone(phone).orElse(null);
            if (client == null || client.getTelegramChatId() == null) {
                throw new TelegramNotLinkedException("Бұл нөмір Telegram-ботпен байланыстырылмаған");
            }
            telegramClient.sendMessage(client.getTelegramChatId(), "🔒 Mazir қызметіне кіру коды: " + code);
        }
        redisTemplate.opsForValue().set("otp:" + phone, code, otpTtl);
    }

    private void findOrCreateByPhone(String phone) {
        if (clientRepository.findByPhone(phone).isPresent()) return;
        clientRepository.save(Client.builder().phone(phone).anonymous(false).role("client").build());
    }

    @Transactional
    public AuthResponse verifyPhoneOtp(String phone, String code) {
        String key = "otp:" + phone;
        String savedCode = redisTemplate.opsForValue().get(key);
        if (savedCode == null || !savedCode.equals(code)) {
            throw new BadCredentialsApiException("Код қате немесе оның мерзімі өтіп кетті");
        }
        redisTemplate.delete(key);

        Client client = clientRepository.findByPhone(phone)
            .orElseThrow(() -> new NotFoundException("User not found"));
        return issueTokens(client);
    }

    private String generateOtp() {
        return String.valueOf(1000 + RANDOM.nextInt(9000));
    }

    /** Mirrors the web app's silent anonymous sign-in fallback — every mobile install
     * gets a real user id immediately, upgradeable later via register(). */
    @Transactional
    public AuthResponse continueAsGuest() {
        Client client = Client.builder()
            .anonymous(true)
            .role("client")
            .build();
        clientRepository.save(client);
        return issueTokens(client);
    }

    @Transactional
    public AuthResponse refresh(String refreshToken) {
        UUID userId = refreshTokenService.consume(refreshToken);
        Client client = clientRepository.findById(userId)
            .orElseThrow(() -> new NotFoundException("User not found"));
        return issueTokens(client);
    }

    @Transactional
    public void logout(UUID userId) {
        refreshTokenService.revokeAll(userId);
    }

    private AuthResponse issueTokens(Client client) {
        String accessToken = jwtService.generateAccessToken(client);
        String refreshToken = refreshTokenService.issue(client.getId());
        return new AuthResponse(
            accessToken,
            refreshToken,
            jwtService.accessTokenTtlSeconds(),
            new AuthResponse.UserSummary(
                client.getId().toString(),
                client.getEmail(),
                client.getFullName(),
                client.getRole(),
                client.isAnonymous()
            )
        );
    }
}
