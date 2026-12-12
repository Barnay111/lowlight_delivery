package kz.fangapp.backend.dto.loyalty;

import java.math.BigDecimal;
import java.time.Instant;

/** One venue's bonus balance for the client. */
public record LoyaltyBalanceResponse(
    String restaurantId,     // database id
    String venueKey,         // app key ("rest_bk"), matches CatalogResponse.Venue.id
    String restaurantName,
    BigDecimal balance,
    Instant expiresAt,       // null when the venue has no program rules
    boolean accruing,        // false = the venue paused its program, balance is still spendable
    BigDecimal accrualPercent,
    BigDecimal maxRedeemPercent
) {}
