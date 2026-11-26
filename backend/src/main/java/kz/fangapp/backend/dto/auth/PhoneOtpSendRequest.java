package kz.fangapp.backend.dto.auth;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

public record PhoneOtpSendRequest(
    @NotBlank @Pattern(regexp = "^\\+[1-9]\\d{6,14}$", message = "must be E.164, e.g. +77071234567") String phone,
    @NotBlank @Pattern(regexp = "^(telegram|sms|whatsapp)$") String channel
) {}
