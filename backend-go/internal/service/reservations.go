package service

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"

	"lowlight/backend/internal/apperr"
	"lowlight/backend/internal/db"
	"lowlight/backend/internal/store"
)

// Table bookings: double-booking and working-hours checks happen here, server-side.

const reservationMinutes = 90

const microsPerMinute = 60_000_000
const microsPerDay = 24 * 60 * microsPerMinute

func (s *Service) Tables(ctx context.Context, cafeID uuid.UUID) ([]RestaurantTableResponse, error) {
	tables, err := store.ListActiveTables(ctx, s.pool, cafeID)
	if err != nil {
		return nil, err
	}
	out := make([]RestaurantTableResponse, 0, len(tables))
	for _, t := range tables {
		out = append(out, RestaurantTableResponse{ID: t.ID.String(), TableNumber: t.TableNumber, Capacity: t.Capacity})
	}
	return out, nil
}

type CreateReservationRequest struct {
	CafeID        string  `json:"cafeId"`
	TableID       string  `json:"tableId"`
	CustomerName  string  `json:"customerName"`
	CustomerPhone string  `json:"customerPhone"`
	Date          *Date   `json:"date"`
	Time          *Clock  `json:"time"`
	GuestsCount   int     `json:"guestsCount"`
	Notes         *string `json:"notes"`
}

func (s *Service) CreateReservation(ctx context.Context, userID uuid.UUID, req CreateReservationRequest) (*ReservationResponse, error) {
	cafeID, err := parseID("cafeId", req.CafeID)
	if err != nil {
		return nil, err
	}
	tableID, err := parseID("tableId", req.TableID)
	if err != nil {
		return nil, err
	}
	var out *ReservationResponse
	err = s.inTx(ctx, func(tx pgx.Tx) error {
		r, err := store.GetRestaurant(ctx, tx, cafeID)
		if err != nil {
			return orNotFound(err, "Restaurant not found: %s", cafeID)
		}
		if !r.BookingEnabled {
			return apperr.Conflict("Restaurant does not accept table reservations")
		}
		table, err := store.GetTable(ctx, tx, tableID)
		if err != nil {
			return orNotFound(err, "Table not found: %s", tableID)
		}
		if table.CafeID != cafeID {
			return apperr.Conflict("Table does not belong to this restaurant")
		}
		if int32(req.GuestsCount) > table.Capacity {
			return apperr.Conflict("Table capacity (%d) is smaller than the party size", table.Capacity)
		}
		start := req.Time.Time
		if err := validateWorkingHours(ctx, tx, cafeID, req.Date.Time, start); err != nil {
			return err
		}
		if err := validateNoOverlap(ctx, tx, tableID, req.Date.Time, start); err != nil {
			return err
		}
		res := &store.Reservation{CafeID: cafeID, TableID: tableID, UserID: userID, CustomerName: req.CustomerName,
			CustomerPhone: req.CustomerPhone, ReservationDate: req.Date.Time, ReservationTime: start,
			DurationMinutes: reservationMinutes, GuestsCount: int32(req.GuestsCount), Notes: req.Notes}
		if err := store.InsertReservation(ctx, tx, res); err != nil {
			return err
		}
		out = toReservation(res, table.TableNumber)
		return nil
	})
	return out, err
}

// validateWorkingHours: same-day shifts only — overnight shifts (close < open) are not handled.
func validateWorkingHours(ctx context.Context, q db.DBTX, cafeID uuid.UUID, date time.Time, start pgtype.Time) error {
	day := int32(date.Weekday()) // 0 = Sunday ... 6 = Saturday
	hours, err := store.ListWorkingHours(ctx, q, cafeID)
	if err != nil {
		return err
	}
	var today *store.WorkingHours
	for i := range hours {
		if hours[i].DayOfWeek == day {
			today = &hours[i]
			break
		}
	}
	if today == nil {
		return apperr.Conflict("No working hours configured for this day")
	}
	if today.DayOff {
		return apperr.Conflict("Restaurant is closed on the selected day")
	}
	end := start.Microseconds + reservationMinutes*microsPerMinute
	wraps := end >= microsPerDay // LocalTime.plusMinutes wraps past midnight
	startsBeforeOpen := today.OpenTime.Valid && start.Microseconds < today.OpenTime.Microseconds
	endsAfterClose := today.CloseTime.Valid && (end%microsPerDay > today.CloseTime.Microseconds || wraps)
	if startsBeforeOpen || endsAfterClose {
		return apperr.Conflict("Selected time is outside the restaurant's working hours (%s-%s)",
			javaTime(today.OpenTime), javaTime(today.CloseTime))
	}
	return nil
}

func validateNoOverlap(ctx context.Context, q db.DBTX, tableID uuid.UUID, date time.Time, start pgtype.Time) error {
	existing, err := store.ListTableReservations(ctx, q, tableID, date, "cancelled")
	if err != nil {
		return err
	}
	newStart, newEnd := start.Microseconds, start.Microseconds+reservationMinutes*microsPerMinute
	for _, other := range existing {
		otherStart := other.ReservationTime.Microseconds
		otherEnd := otherStart + int64(other.DurationMinutes)*microsPerMinute
		if newStart < otherEnd && otherStart < newEnd {
			return apperr.Conflict("This table is already booked from %s to %s",
				javaTime(other.ReservationTime), javaTime(pgtype.Time{Microseconds: otherEnd % microsPerDay, Valid: true}))
		}
	}
	return nil
}

// javaTime prints a time of day like java.time.LocalTime: "18:30", or "18:30:15" with seconds.
func javaTime(t pgtype.Time) string {
	if !t.Valid {
		return "null"
	}
	if (t.Microseconds/1_000_000)%60 != 0 {
		return clockString(t, true)
	}
	return clockString(t, false)
}

func (s *Service) UserReservations(ctx context.Context, userID uuid.UUID) ([]ReservationResponse, error) {
	list, err := store.ListReservationsByUser(ctx, s.pool, userID)
	if err != nil {
		return nil, err
	}
	out := make([]ReservationResponse, 0, len(list))
	for _, r := range list {
		out = append(out, *toReservation(r, s.tableNumber(ctx, r.TableID)))
	}
	return out, nil
}

func (s *Service) UserReservation(ctx context.Context, userID, id uuid.UUID) (*ReservationResponse, error) {
	r, err := store.GetReservation(ctx, s.pool, id)
	if err != nil {
		return nil, orNotFound(err, "Reservation not found: %s", id)
	}
	if r.UserID != userID {
		return nil, apperr.Forbidden("This reservation does not belong to you")
	}
	return toReservation(r, s.tableNumber(ctx, r.TableID)), nil
}

func (s *Service) tableNumber(ctx context.Context, tableID uuid.UUID) string {
	t, err := store.GetTable(ctx, s.pool, tableID)
	if errors.Is(err, store.ErrNotFound) || err != nil {
		return "?"
	}
	return t.TableNumber
}

func toReservation(r *store.Reservation, tableNumber string) *ReservationResponse {
	return &ReservationResponse{ID: r.ID.String(), CafeID: r.CafeID.String(), TableID: r.TableID.String(),
		TableNumber: tableNumber, Status: r.Status, CustomerName: r.CustomerName, CustomerPhone: r.CustomerPhone,
		Date: Date{r.ReservationDate}, Time: Clock{r.ReservationTime}, DurationMinutes: r.DurationMinutes,
		GuestsCount: r.GuestsCount, Notes: r.Notes}
}
