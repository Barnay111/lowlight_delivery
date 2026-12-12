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

/** A venue's own bonus program. The venue funds it; the platform only enforces the rules (see V42). */
@Entity
@Table(name = "loyalty_programs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LoyaltyProgram {

    @Id
    @Column(name = "restaurant_id")
    private UUID restaurantId;

    @Column(nullable = false)
    private boolean enabled;

    @Column(name = "accrual_percent", nullable = false)
    private BigDecimal accrualPercent;

    @Column(name = "max_redeem_percent", nullable = false)
    private BigDecimal maxRedeemPercent;

    @Column(name = "inactivity_expiry_days", nullable = false)
    private int inactivityExpiryDays;

    @Column(name = "rules_updated_at", nullable = false)
    private Instant rulesUpdatedAt;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        createdAt = now;
        updatedAt = now;
        if (rulesUpdatedAt == null) {
            rulesUpdatedAt = now;
        }
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }
}
