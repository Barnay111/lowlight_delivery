package kz.fangapp.backend.security;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.UUID;
import kz.fangapp.backend.domain.RefreshToken;
import kz.fangapp.backend.exception.InvalidTokenException;
import kz.fangapp.backend.repository.RefreshTokenRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/** Opaque, high-entropy refresh tokens — only a SHA-256 hash is persisted, so a leaked
 * database dump doesn't hand out usable tokens. Rotated on every use (old one revoked). */
@Service
public class RefreshTokenService {

    private static final SecureRandom RANDOM = new SecureRandom();

    private final RefreshTokenRepository repository;
    private final long ttlDays;

    public RefreshTokenService(RefreshTokenRepository repository, @Value("${mazir.jwt.refresh-token-ttl-days}") long ttlDays) {
        this.repository = repository;
        this.ttlDays = ttlDays;
    }

    public String issue(UUID userId) {
        byte[] bytes = new byte[48];
        RANDOM.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);

        repository.save(RefreshToken.builder()
            .userId(userId)
            .tokenHash(hash(token))
            .expiresAt(Instant.now().plus(ttlDays, ChronoUnit.DAYS))
            .build());

        return token;
    }

    /** Validates the token, revokes it, and returns the owning user id — call {@link #issue} again for rotation. */
    public UUID consume(String token) {
        RefreshToken stored = repository.findByTokenHash(hash(token))
            .orElseThrow(() -> new InvalidTokenException("Unknown refresh token"));

        if (stored.isRevoked() || stored.getExpiresAt().isBefore(Instant.now())) {
            throw new InvalidTokenException("Refresh token expired or already used");
        }

        stored.setRevoked(true);
        repository.save(stored);
        return stored.getUserId();
    }

    public void revokeAll(UUID userId) {
        repository.revokeAllForUser(userId);
    }

    private String hash(String token) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            byte[] hashed = digest.digest(token.getBytes(StandardCharsets.UTF_8));
            return Base64.getEncoder().encodeToString(hashed);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 not available", e);
        }
    }
}
