package kz.fangapp.backend.dto.onboarding;

import jakarta.validation.constraints.NotBlank;

public record OnboardRestaurantRequest(
    @NotBlank String nameRu,
    String nameKk,
    @NotBlank String address,
    @NotBlank String phone,
    String city,
    String requisitesUrl
) {}
