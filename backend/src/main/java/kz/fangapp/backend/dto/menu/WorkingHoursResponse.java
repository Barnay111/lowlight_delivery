package kz.fangapp.backend.dto.menu;

public record WorkingHoursResponse(
    Integer dayOfWeek,
    String openTime,
    String closeTime,
    boolean dayOff
) {}
