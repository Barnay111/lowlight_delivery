package kz.fangapp.backend.domain;

import jakarta.persistence.*;
import java.time.LocalTime;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "working_hours")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WorkingHours {

    @Id
    @GeneratedValue
    private UUID id;

    @Column(name = "cafe_id", nullable = false)
    private UUID cafeId;

    /** 0 = Sunday ... 6 = Saturday, matching the web app's original Postgres convention. */
    @Column(name = "day_of_week", nullable = false)
    private Integer dayOfWeek;

    @Column(name = "open_time")
    private LocalTime openTime;

    @Column(name = "close_time")
    private LocalTime closeTime;

    @Column(name = "is_day_off", nullable = false)
    @Builder.Default
    private boolean dayOff = false;
}
