package kz.fangapp.backend.repository;

import java.util.UUID;
import kz.fangapp.backend.domain.LoyaltyProgram;
import org.springframework.data.jpa.repository.JpaRepository;

public interface LoyaltyProgramRepository extends JpaRepository<LoyaltyProgram, UUID> {
}
