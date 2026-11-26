package kz.fangapp.backend.controller;

import jakarta.validation.Valid;
import kz.fangapp.backend.dto.auth.AuthResponse;
import kz.fangapp.backend.dto.auth.GoogleAuthRequest;
import kz.fangapp.backend.dto.auth.LoginRequest;
import kz.fangapp.backend.dto.auth.PhoneOtpSendRequest;
import kz.fangapp.backend.dto.auth.PhoneOtpVerifyRequest;
import kz.fangapp.backend.dto.auth.RefreshRequest;
import kz.fangapp.backend.dto.auth.RegisterRequest;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.AuthService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    public AuthResponse register(@Valid @RequestBody RegisterRequest request) {
        return authService.register(request);
    }

    @PostMapping("/login")
    public AuthResponse login(@Valid @RequestBody LoginRequest request) {
        return authService.login(request);
    }

    @PostMapping("/google")
    public AuthResponse google(@Valid @RequestBody GoogleAuthRequest request) {
        return authService.loginWithGoogle(request.idToken());
    }

    @PostMapping("/otp/send")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void sendPhoneOtp(@Valid @RequestBody PhoneOtpSendRequest request) {
        authService.sendPhoneOtp(request.phone(), request.channel());
    }

    @PostMapping("/otp/verify")
    public AuthResponse verifyPhoneOtp(@Valid @RequestBody PhoneOtpVerifyRequest request) {
        return authService.verifyPhoneOtp(request.phone(), request.code());
    }

    @PostMapping("/guest")
    public AuthResponse guest() {
        return authService.continueAsGuest();
    }

    @PostMapping("/refresh")
    public AuthResponse refresh(@Valid @RequestBody RefreshRequest request) {
        return authService.refresh(request.refreshToken());
    }

    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(@AuthenticationPrincipal AuthenticatedUser user) {
        authService.logout(user.id());
    }
}
