package kz.fangapp.backend.dto.reservation;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.time.LocalTime;

public record CreateReservationRequest(
    @NotBlank String cafeId,
    @NotBlank String tableId,
    @NotBlank String customerName,
    @NotBlank String customerPhone,
    @NotNull LocalDate date,
    @NotNull LocalTime time,
    @Min(1) int guestsCount,
    String notes
) {}
