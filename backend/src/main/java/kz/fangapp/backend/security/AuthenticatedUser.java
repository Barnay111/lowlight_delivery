package kz.fangapp.backend.security;

import java.util.UUID;

/** The JWT principal set on the SecurityContext — deliberately not a full UserDetails/DB
 * lookup per request, since all we need per-request is available directly from JWT claims. */
public record AuthenticatedUser(UUID id, String email, String role, boolean anonymous) {}
