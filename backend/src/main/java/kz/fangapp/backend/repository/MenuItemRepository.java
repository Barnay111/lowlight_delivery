package kz.fangapp.backend.repository;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.MenuItem;
import org.springframework.data.domain.Limit;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MenuItemRepository extends JpaRepository<MenuItem, UUID> {
    List<MenuItem> findByCafeIdOrderBySortOrderAsc(UUID cafeId);
    List<MenuItem> findByAvailableTrueAndStopListFalseOrderByCreatedAtDesc(Limit limit);
    List<MenuItem> findByCategoryId(UUID categoryId);
}
