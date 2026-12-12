package kz.fangapp.backend.dto.courier;

import java.math.BigDecimal;

public record CourierMeResponse(
    String id,
    String fullName,
    String phone,
    String email,
    boolean onShift,
    int commissionPercent,
    int todayDeliveries,
    BigDecimal todayEarnings
) {}
