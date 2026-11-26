package kz.fangapp.backend.dto.favorite;

import jakarta.validation.constraints.NotBlank;

public record ToggleFavoriteRequest(@NotBlank String cafeId) {}
