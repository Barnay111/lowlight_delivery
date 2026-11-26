package kz.fangapp.backend.dto.profile;

public record ProfileResponse(
    String id,
    String email,
    String fullName,
    String phone,
    boolean anonymous,
    boolean notifyOrderUpdates,
    boolean notifyPromotions
) {}
