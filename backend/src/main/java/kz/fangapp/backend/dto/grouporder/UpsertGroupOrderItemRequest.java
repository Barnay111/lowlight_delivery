package kz.fangapp.backend.dto.grouporder;

import jakarta.validation.constraints.NotBlank;

public record UpsertGroupOrderItemRequest(
    @NotBlank String menuItemId,
    @NotBlank String userName,
    int quantity
) {}
