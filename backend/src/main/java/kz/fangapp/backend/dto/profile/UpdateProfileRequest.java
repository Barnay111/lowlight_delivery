package kz.fangapp.backend.dto.profile;

public record UpdateProfileRequest(
    String fullName,
    String phone,
    Boolean notifyOrderUpdates,
    Boolean notifyPromotions
) {}
