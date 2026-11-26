package kz.fangapp.backend.repository;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Reservation;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ReservationRepository extends JpaRepository<Reservation, UUID> {
    List<Reservation> findByUserIdOrderByReservationDateDescReservationTimeDesc(UUID userId);

    List<Reservation> findByTableIdAndReservationDateAndStatusNot(UUID tableId, LocalDate date, String excludedStatus);
}
