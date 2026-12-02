package kz.fangapp.backend.dto.auth;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record RegisterRequest(
    @NotBlank @Email String email,
    // Same rules as the mobile apps: 8-64 printable ASCII chars (Latin letters, digits, symbols),
    // at least one letter and one digit; no spaces, Cyrillic or other scripts.
    @NotBlank
    @Size(min = 8, max = 64)
    @Pattern(regexp = "^(?=.*[A-Za-z])(?=.*\\d)[\\x21-\\x7E]+$",
             message = "must be 8-64 Latin letters, digits or symbols with at least one letter and one digit")
    String password,
    @NotBlank String fullName,
    // Version of Terms / Privacy Policy / consent the user ticked on the sign-up screen
    @NotBlank @Size(max = 32) String consentVersion
) {}
