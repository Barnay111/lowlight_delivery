package kz.fangapp.backend.dto.loyalty;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

/** Venue-side rules. The bounds are the platform's limits (mirrored by DB checks in V42). */
public record LoyaltyProgramUpsertRequest(
    boolean enabled,
    @NotNull @DecimalMin("0") @DecimalMax("30") BigDecimal accrualPercent,
    @NotNull @DecimalMin("0") @DecimalMax("100") BigDecimal maxRedeemPercent,
    @Min(30) @Max(365) int inactivityExpiryDays
) {}
