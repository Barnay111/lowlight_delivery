package kz.fangapp.backend.repository;

import java.util.UUID;
import kz.fangapp.backend.domain.GroupOrder;
import org.springframework.data.jpa.repository.JpaRepository;

public interface GroupOrderRepository extends JpaRepository<GroupOrder, UUID> {
}
