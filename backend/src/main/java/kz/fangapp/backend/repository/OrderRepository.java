package kz.fangapp.backend.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Order;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface OrderRepository extends JpaRepository<Order, UUID> {

    @Query("select distinct o from Order o left join fetch o.items where o.userId = :userId order by o.createdAt desc")
    List<Order> findByUserIdOrderByCreatedAtDesc(@Param("userId") UUID userId);

    @Query("select o from Order o left join fetch o.items where o.id = :id")
    Optional<Order> findByIdFetchingItems(@Param("id") UUID id);

    @Query("select distinct o from Order o left join fetch o.items where o.cafeId = :cafeId order by o.createdAt desc")
    List<Order> findByCafeIdOrderByCreatedAtDesc(@Param("cafeId") UUID cafeId);
}
