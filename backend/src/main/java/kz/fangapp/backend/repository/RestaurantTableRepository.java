package kz.fangapp.backend.repository;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.RestaurantTable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface RestaurantTableRepository extends JpaRepository<RestaurantTable, UUID> {
    List<RestaurantTable> findByCafeIdAndActiveTrue(UUID cafeId);
}
