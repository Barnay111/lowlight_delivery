package kz.fangapp.backend.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import kz.fangapp.backend.domain.Restaurant;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface RestaurantRepository extends JpaRepository<Restaurant, UUID> {

    List<Restaurant> findByStatusOrderByRatingDesc(String status);

    /** Native, not JPQL: Postgres' `text[] @> array[?]` (cuisine_tags contains the
     * requested tag) has no JPQL equivalent MapStruct/Hibernate can translate. */
    @Query(
        value = """
            select * from restaurants r
            where r.status = 'open'
              and (:query is null or :query = '' or
                   lower(r.name_ru) like lower(concat('%', cast(:query as text), '%')) or
                   lower(r.name_kk) like lower(concat('%', cast(:query as text), '%')) or
                   lower(r.name_en) like lower(concat('%', cast(:query as text), '%')))
              and (:city is null or :city = '' or r.city = cast(:city as text))
              and (:tag is null or :tag = '' or r.cuisine_tags @> array[cast(:tag as text)])
            order by r.rating desc nulls last
            """,
        nativeQuery = true
    )
    List<Restaurant> search(@Param("query") String query, @Param("city") String city, @Param("tag") String tag);

    List<Restaurant> findByOwnerIdAndStatusAndIdNot(UUID ownerId, String status, UUID excludedId);

    Optional<Restaurant> findFirstByOwnerId(UUID ownerId);

    List<Restaurant> findByIdIn(List<UUID> ids);
}
