package kz.fangapp.backend.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.GroupOrderItem;
import org.springframework.data.jpa.repository.JpaRepository;

public interface GroupOrderItemRepository extends JpaRepository<GroupOrderItem, UUID> {
    List<GroupOrderItem> findByGroupOrderIdOrderByCreatedAtAsc(UUID groupOrderId);
    Optional<GroupOrderItem> findByGroupOrderIdAndUserIdAndMenuItemId(UUID groupOrderId, UUID userId, UUID menuItemId);
    void deleteByGroupOrderId(UUID groupOrderId);
}
