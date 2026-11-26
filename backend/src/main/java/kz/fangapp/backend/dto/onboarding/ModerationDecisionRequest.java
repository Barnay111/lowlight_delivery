package kz.fangapp.backend.dto.onboarding;

import jakarta.validation.constraints.Pattern;

public record ModerationDecisionRequest(
    @Pattern(regexp = "approved|rejected") String status
) {}
