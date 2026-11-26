package kz.fangapp.backend.dto.reservation;

import java.time.LocalDate;
import java.time.LocalTime;

public record ReservationResponse(
    String id,
    String cafeId,
    String tableId,
    String tableNumber,
    String status,
    String customerName,
    String customerPhone,
    LocalDate date,
    LocalTime time,
    int durationMinutes,
    int guestsCount,
    String notes
) {}
