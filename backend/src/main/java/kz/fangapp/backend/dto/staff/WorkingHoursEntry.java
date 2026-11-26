package kz.fangapp.backend.dto.staff;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import java.time.LocalTime;

public record WorkingHoursEntry(
    @Min(0) @Max(6) int dayOfWeek,
    LocalTime openTime,
    LocalTime closeTime,
    boolean dayOff
) {}
