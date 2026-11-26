package kz.fangapp.backend.repository;

import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.WorkingHours;
import org.springframework.data.jpa.repository.JpaRepository;

public interface WorkingHoursRepository extends JpaRepository<WorkingHours, UUID> {
    List<WorkingHours> findByCafeId(UUID cafeId);

    /** Batched lookup for list screens — one query for N restaurants instead of N. */
    List<WorkingHours> findByCafeIdIn(List<UUID> cafeIds);
}
