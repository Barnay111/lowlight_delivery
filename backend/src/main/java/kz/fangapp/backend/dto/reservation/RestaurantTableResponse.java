package kz.fangapp.backend.dto.reservation;

public record RestaurantTableResponse(
    String id,
    String tableNumber,
    int capacity
) {}
