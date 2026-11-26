package kz.fangapp.backend.dto.auth;

public record AuthResponse(
    String accessToken,
    String refreshToken,
    long expiresInSeconds,
    UserSummary user
) {
    public record UserSummary(String id, String email, String fullName, String role, boolean anonymous) {}
}
