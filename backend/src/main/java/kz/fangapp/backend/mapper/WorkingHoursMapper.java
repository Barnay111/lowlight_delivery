package kz.fangapp.backend.mapper;

import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import kz.fangapp.backend.domain.WorkingHours;
import kz.fangapp.backend.dto.menu.WorkingHoursResponse;
import org.mapstruct.Mapper;

@Mapper(componentModel = "spring")
public interface WorkingHoursMapper {
    WorkingHoursResponse toResponse(WorkingHours workingHours);

    default String map(LocalTime time) {
        return time == null ? null : time.format(DateTimeFormatter.ofPattern("HH:mm"));
    }
}
