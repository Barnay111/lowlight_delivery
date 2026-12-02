package kz.fangapp.backend.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "clients")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Client {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(unique = true)
    private String email;

    @Column(name = "password_hash")
    private String passwordHash;

    @Column(name = "google_sub", unique = true)
    private String googleSub;

    @Column(name = "full_name")
    private String fullName;

    private String phone;

    @Column(name = "telegram_chat_id", unique = true)
    private Long telegramChatId;

    @Column(name = "is_anonymous", nullable = false)
    @Builder.Default
    private boolean anonymous = false;

    @Column(nullable = false)
    @Builder.Default
    private String role = "client";

    @Column(name = "loyalty_points", nullable = false)
    @Builder.Default
    private BigDecimal loyaltyPoints = BigDecimal.ZERO;

    @Column(name = "fcm_token")
    private String fcmToken;

    @Column(name = "notify_order_updates", nullable = false)
    @Builder.Default
    private boolean notifyOrderUpdates = true;

    @Column(name = "notify_promotions", nullable = false)
    @Builder.Default
    private boolean notifyPromotions = true;

    /** Version of the legal documents accepted at sign-up and when (personal-data consent, RK Law 94-V). */
    @Column(name = "consent_version")
    private String consentVersion;

    @Column(name = "consent_accepted_at")
    private Instant consentAcceptedAt;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        createdAt = now;
        updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }
}
