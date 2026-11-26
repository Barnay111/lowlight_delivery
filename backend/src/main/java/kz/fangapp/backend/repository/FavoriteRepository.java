package kz.fangapp.backend.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Favorite;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FavoriteRepository extends JpaRepository<Favorite, UUID> {
    List<Favorite> findByUserId(UUID userId);
    Optional<Favorite> findByUserIdAndCafeId(UUID userId, UUID cafeId);
    void deleteByUserIdAndCafeId(UUID userId, UUID cafeId);
}
