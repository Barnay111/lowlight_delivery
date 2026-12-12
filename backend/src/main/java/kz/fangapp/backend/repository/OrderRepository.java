package kz.fangapp.backend.repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface OrderRepository extends JpaRepository<Order, UUID> {

    @Query("select distinct o from Order o left join fetch o.items where o.userId = :userId order by o.createdAt desc")
    List<Order> findByUserIdOrderByCreatedAtDesc(@Param("userId") UUID userId);

    @Query("select o from Order o left join fetch o.items where o.id = :id")
    Optional<Order> findByIdFetchingItems(@Param("id") UUID id);

    @Query("select distinct o from Order o left join fetch o.items where o.cafeId = :cafeId order by o.createdAt desc")
    List<Order> findByCafeIdOrderByCreatedAtDesc(@Param("cafeId") UUID cafeId);

    /** Delivery orders nobody has taken yet that the venue is already working on. */
    @Query("select distinct o from Order o left join fetch o.items where o.orderType = 'delivery' and o.courierId is null "
        + "and o.status in ('confirmed', 'preparing', 'ready') and o.createdAt > :since order by o.createdAt asc")
    List<Order> findUnassignedDeliveries(@Param("since") Instant since);

    /** How many delivery orders are waiting for a courier right now (demand for surge pricing). */
    @Query("select count(o) from Order o where o.orderType = 'delivery' and o.courierId is null "
        + "and o.status in ('pending', 'confirmed', 'preparing', 'ready') and o.createdAt > :since")
    long countWaitingForCourier(@Param("since") Instant since);

    @Query("select distinct o from Order o left join fetch o.items where o.courierId = :courierId order by o.createdAt desc")
    List<Order> findByCourierId(@Param("courierId") UUID courierId);

    /** Atomic take: succeeds for exactly one courier even if several tap "accept" at once. */
    @Modifying
    @Query("update Order o set o.courierId = :courierId, o.courierAssignedAt = :now, o.updatedAt = :now "
        + "where o.id = :id and o.courierId is null and o.orderType = 'delivery' "
        + "and o.status in ('confirmed', 'preparing', 'ready')")
    int assignCourier(@Param("id") UUID id, @Param("courierId") UUID courierId, @Param("now") Instant now);
}
