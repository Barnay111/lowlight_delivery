package kz.fangapp.backend.dto.staff;

import java.math.BigDecimal;
import java.time.LocalDate;

public record AnalyticsResponse(
    LocalDate date,
    int orderCount,
    BigDecimal revenue,
    BigDecimal averageCheck
) {}
