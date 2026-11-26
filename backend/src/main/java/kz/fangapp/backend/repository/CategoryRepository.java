package kz.fangapp.backend.repository;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Category;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CategoryRepository extends JpaRepository<Category, UUID> {
    List<Category> findByCafeIdAndActiveTrueOrderBySortOrderAsc(UUID cafeId);
    List<Category> findByCafeIdOrderBySortOrderAsc(UUID cafeId);
    List<Category> findByCafeIdIsNullAndActiveTrueOrderBySortOrderAsc();
}
