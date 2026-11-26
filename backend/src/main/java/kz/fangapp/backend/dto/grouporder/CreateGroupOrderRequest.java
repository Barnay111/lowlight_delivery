package kz.fangapp.backend.dto.grouporder;

import jakarta.validation.constraints.NotBlank;

public record CreateGroupOrderRequest(@NotBlank String cafeId) {}
