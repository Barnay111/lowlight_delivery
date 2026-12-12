package kz.fangapp.backend.repository;

import java.util.UUID;
import kz.fangapp.backend.domain.CourierProfile;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CourierProfileRepository extends JpaRepository<CourierProfile, UUID> {
    long countByOnShiftTrue();
}
