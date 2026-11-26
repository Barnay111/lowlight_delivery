package kz.fangapp.backend.dto.order;

import jakarta.validation.constraints.Pattern;

public record UpdateOrderStatusRequest(
    @Pattern(regexp = "pending|confirmed|preparing|ready|delivering|delivered|cancelled") String status
) {}
