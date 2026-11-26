package kz.fangapp.backend.service;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;
import kz.fangapp.backend.domain.Reservation;
import kz.fangapp.backend.domain.Restaurant;
import kz.fangapp.backend.domain.RestaurantTable;
import kz.fangapp.backend.domain.WorkingHours;
import kz.fangapp.backend.dto.reservation.CreateReservationRequest;
import kz.fangapp.backend.dto.reservation.ReservationResponse;
import kz.fangapp.backend.dto.reservation.RestaurantTableResponse;
import kz.fangapp.backend.exception.ConflictException;
import kz.fangapp.backend.exception.ForbiddenException;
import kz.fangapp.backend.exception.NotFoundException;
import kz.fangapp.backend.repository.ReservationRepository;
import kz.fangapp.backend.repository.RestaurantRepository;
import kz.fangapp.backend.repository.RestaurantTableRepository;
import kz.fangapp.backend.repository.WorkingHoursRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Mirrors the intent of the web app's POST /api/reservations route (the "safer,
 * server-validated" path the original plan singled out as the one canonical booking
 * flow to keep) — double-booking overlap and working-hours checks happen here, not
 * on-device, and the client can't bypass them.
 */
@Service
public class ReservationService {

    private final ReservationRepository reservationRepository;
    private final RestaurantRepository restaurantRepository;
    private final RestaurantTableRepository tableRepository;
    private final WorkingHoursRepository workingHoursRepository;

    public ReservationService(
        ReservationRepository reservationRepository,
        RestaurantRepository restaurantRepository,
        RestaurantTableRepository tableRepository,
        WorkingHoursRepository workingHoursRepository
    ) {
        this.reservationRepository = reservationRepository;
        this.restaurantRepository = restaurantRepository;
        this.tableRepository = tableRepository;
        this.workingHoursRepository = workingHoursRepository;
    }

    @Transactional(readOnly = true)
    public List<RestaurantTableResponse> listTables(UUID cafeId) {
        return tableRepository.findByCafeIdAndActiveTrue(cafeId).stream()
            .map(t -> new RestaurantTableResponse(t.getId().toString(), t.getTableNumber(), t.getCapacity()))
            .toList();
    }

    @Transactional
    public ReservationResponse create(UUID userId, CreateReservationRequest request) {
        UUID cafeId = UUID.fromString(request.cafeId());
        UUID tableId = UUID.fromString(request.tableId());

        Restaurant restaurant = restaurantRepository.findById(cafeId)
            .orElseThrow(() -> new NotFoundException("Restaurant not found: " + cafeId));
        if (!restaurant.isBookingEnabled()) {
            throw new ConflictException("Restaurant does not accept table reservations");
        }

        RestaurantTable table = tableRepository.findById(tableId)
            .orElseThrow(() -> new NotFoundException("Table not found: " + tableId));
        if (!table.getCafeId().equals(cafeId)) {
            throw new ConflictException("Table does not belong to this restaurant");
        }
        if (request.guestsCount() > table.getCapacity()) {
            throw new ConflictException("Table capacity (" + table.getCapacity() + ") is smaller than the party size");
        }

        int durationMinutes = 90;
        validateWithinWorkingHours(cafeId, request.date(), request.time(), durationMinutes);
        validateNoOverlap(tableId, request.date(), request.time(), durationMinutes);

        Reservation reservation = Reservation.builder()
            .cafeId(cafeId)
            .tableId(tableId)
            .userId(userId)
            .customerName(request.customerName())
            .customerPhone(request.customerPhone())
            .reservationDate(request.date())
            .reservationTime(request.time())
            .durationMinutes(durationMinutes)
            .guestsCount(request.guestsCount())
            .notes(request.notes())
            .build();

        reservationRepository.save(reservation);
        return toResponse(reservation, table.getTableNumber());
    }

    @Transactional(readOnly = true)
    public List<ReservationResponse> listForUser(UUID userId) {
        return reservationRepository.findByUserIdOrderByReservationDateDescReservationTimeDesc(userId).stream()
            .map(r -> toResponse(r, tableRepository.findById(r.getTableId()).map(RestaurantTable::getTableNumber).orElse("?")))
            .toList();
    }

    @Transactional(readOnly = true)
    public ReservationResponse getForUser(UUID userId, UUID reservationId) {
        Reservation reservation = reservationRepository.findById(reservationId)
            .orElseThrow(() -> new NotFoundException("Reservation not found: " + reservationId));
        if (!reservation.getUserId().equals(userId)) {
            throw new ForbiddenException("This reservation does not belong to you");
        }
        String tableNumber = tableRepository.findById(reservation.getTableId()).map(RestaurantTable::getTableNumber).orElse("?");
        return toResponse(reservation, tableNumber);
    }

    private void validateWithinWorkingHours(UUID cafeId, LocalDate date, LocalTime time, int durationMinutes) {
        int dayOfWeek = date.getDayOfWeek().getValue() % 7; // Postgres convention: 0=Sunday..6=Saturday; java DayOfWeek: 1=Monday..7=Sunday
        List<WorkingHours> hours = workingHoursRepository.findByCafeId(cafeId);
        WorkingHours today = hours.stream().filter(h -> h.getDayOfWeek() == dayOfWeek).findFirst()
            .orElseThrow(() -> new ConflictException("No working hours configured for this day"));

        if (today.isDayOff()) {
            throw new ConflictException("Restaurant is closed on the selected day");
        }
        LocalTime open = today.getOpenTime();
        LocalTime close = today.getCloseTime();
        LocalTime end = time.plusMinutes(durationMinutes);

        // Same-day shifts only — overnight shifts (close < open) aren't handled here yet.
        boolean startsBeforeOpen = open != null && time.isBefore(open);
        boolean endsAfterClose = close != null && (end.isAfter(close) || end.isBefore(time));
        if (startsBeforeOpen || endsAfterClose) {
            throw new ConflictException("Selected time is outside the restaurant's working hours (" + open + "-" + close + ")");
        }
    }

    private void validateNoOverlap(UUID tableId, LocalDate date, LocalTime time, int durationMinutes) {
        LocalTime newStart = time;
        LocalTime newEnd = time.plusMinutes(durationMinutes);

        List<Reservation> existing = reservationRepository.findByTableIdAndReservationDateAndStatusNot(tableId, date, "cancelled");
        for (Reservation other : existing) {
            LocalTime otherStart = other.getReservationTime();
            LocalTime otherEnd = otherStart.plusMinutes(other.getDurationMinutes());
            boolean overlaps = newStart.isBefore(otherEnd) && otherStart.isBefore(newEnd);
            if (overlaps) {
                throw new ConflictException("This table is already booked from " + otherStart + " to " + otherEnd);
            }
        }
    }

    private ReservationResponse toResponse(Reservation r, String tableNumber) {
        return new ReservationResponse(
            r.getId().toString(),
            r.getCafeId().toString(),
            r.getTableId().toString(),
            tableNumber,
            r.getStatus(),
            r.getCustomerName(),
            r.getCustomerPhone(),
            r.getReservationDate(),
            r.getReservationTime(),
            r.getDurationMinutes(),
            r.getGuestsCount(),
            r.getNotes()
        );
    }
}
