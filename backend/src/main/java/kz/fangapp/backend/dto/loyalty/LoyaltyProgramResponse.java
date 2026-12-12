package kz.fangapp.backend.dto.loyalty;

import java.math.BigDecimal;
import java.time.Instant;

public record LoyaltyProgramResponse(
    boolean enabled,
    BigDecimal accrualPercent,
    BigDecimal maxRedeemPercent,
    int inactivityExpiryDays,
    Instant rulesUpdatedAt
) {}
