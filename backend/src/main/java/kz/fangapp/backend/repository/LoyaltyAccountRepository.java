package kz.fangapp.backend.repository;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.LoyaltyAccount;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface LoyaltyAccountRepository extends JpaRepository<LoyaltyAccount, UUID> {

    List<LoyaltyAccount> findByClientId(UUID clientId);

    Optional<LoyaltyAccount> findByClientIdAndRestaurantId(UUID clientId, UUID restaurantId);

    /** Row lock for every balance change, so two parallel orders cannot both spend the same bonuses. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select a from LoyaltyAccount a where a.clientId = :clientId and a.restaurantId = :restaurantId")
    Optional<LoyaltyAccount> lockByClientIdAndRestaurantId(@Param("clientId") UUID clientId, @Param("restaurantId") UUID restaurantId);

    /** Race-free "create if missing": the unique (client_id, restaurant_id) key makes the loser a no-op. */
    @Modifying
    @Query(value = """
        insert into loyalty_accounts (client_id, restaurant_id)
        values (:clientId, :restaurantId)
        on conflict (client_id, restaurant_id) do nothing
        """, nativeQuery = true)
    void insertIfMissing(@Param("clientId") UUID clientId, @Param("restaurantId") UUID restaurantId);
}
