package kz.fangapp.backend.repository;

import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Client;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ClientRepository extends JpaRepository<Client, UUID> {
    Optional<Client> findByEmail(String email);
    boolean existsByEmail(String email);
    Optional<Client> findByGoogleSub(String googleSub);
    Optional<Client> findByPhone(String phone);
}
