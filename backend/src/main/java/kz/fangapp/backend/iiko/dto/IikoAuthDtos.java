package kz.fangapp.backend.iiko.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

public final class IikoAuthDtos {
    private IikoAuthDtos() {}

    public record TokenRequest(
        String apiLogin
    ) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record TokenResponse(
        String correlationId,
        String token
    ) {}
}
