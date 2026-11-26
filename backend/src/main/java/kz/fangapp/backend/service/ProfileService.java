package kz.fangapp.backend.service;

import java.util.UUID;
import kz.fangapp.backend.domain.Client;
import kz.fangapp.backend.dto.profile.ProfileResponse;
import kz.fangapp.backend.dto.profile.UpdateProfileRequest;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.ClientRepository;
import kz.fangapp.backend.security.RefreshTokenService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProfileService {

    private final ClientRepository clientRepository;
    private final RefreshTokenService refreshTokenService;

    public ProfileService(ClientRepository clientRepository, RefreshTokenService refreshTokenService) {
        this.clientRepository = clientRepository;
        this.refreshTokenService = refreshTokenService;
    }

    @Transactional(readOnly = true)
    public ProfileResponse get(UUID userId) {
        return toResponse(findClient(userId));
    }

    @Transactional
    public ProfileResponse update(UUID userId, UpdateProfileRequest request) {
        Client client = findClient(userId);
        if (request.fullName() != null) client.setFullName(request.fullName());
        if (request.phone() != null) client.setPhone(request.phone());
        if (request.notifyOrderUpdates() != null) client.setNotifyOrderUpdates(request.notifyOrderUpdates());
        if (request.notifyPromotions() != null) client.setNotifyPromotions(request.notifyPromotions());
        clientRepository.save(client);
        return toResponse(client);
    }

    /// Scrubs PII and revokes sessions rather than deleting the row outright — orders,
    /// reservations etc. hold a not-null FK to clients(id) (see V3__orders.sql), so a
    /// hard delete would fail for any client with order history.
    @Transactional
    public void deleteAccount(UUID userId) {
        Client client = findClient(userId);
        client.setEmail(null);
        client.setPasswordHash(null);
        client.setFullName(null);
        client.setPhone(null);
        client.setFcmToken(null);
        client.setAnonymous(true);
        client.setNotifyOrderUpdates(false);
        client.setNotifyPromotions(false);
        clientRepository.save(client);
        refreshTokenService.revokeAll(userId);
    }

    private Client findClient(UUID userId) {
        return clientRepository.findById(userId).orElseThrow(() -> new NotFoundException("Profile not found"));
    }

    private ProfileResponse toResponse(Client client) {
        return new ProfileResponse(
            client.getId().toString(),
            client.getEmail(),
            client.getFullName(),
            client.getPhone(),
            client.isAnonymous(),
            client.isNotifyOrderUpdates(),
            client.isNotifyPromotions()
        );
    }
}
