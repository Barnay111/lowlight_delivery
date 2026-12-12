package kz.fangapp.backend.repository;

import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.LoyaltyTransaction;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LoyaltyTransactionRepository extends JpaRepository<LoyaltyTransaction, UUID> {

    Optional<LoyaltyTransaction> findByOrderIdAndType(UUID orderId, String type);
}
