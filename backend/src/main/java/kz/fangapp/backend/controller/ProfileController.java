package kz.fangapp.backend.controller;

import kz.fangapp.backend.dto.profile.ProfileResponse;
import kz.fangapp.backend.dto.profile.UpdateProfileRequest;
import kz.fangapp.backend.security.AuthenticatedUser;
import kz.fangapp.backend.service.ProfileService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/profile")
public class ProfileController {

    private final ProfileService profileService;

    public ProfileController(ProfileService profileService) {
        this.profileService = profileService;
    }

    @GetMapping
    public ProfileResponse get(@AuthenticationPrincipal AuthenticatedUser user) {
        return profileService.get(user.id());
    }

    @PutMapping
    public ProfileResponse update(@AuthenticationPrincipal AuthenticatedUser user, @RequestBody UpdateProfileRequest request) {
        return profileService.update(user.id(), request);
    }

    @DeleteMapping
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal AuthenticatedUser user) {
        profileService.deleteAccount(user.id());
    }
}
