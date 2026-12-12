package kz.fangapp.backend.service;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import kz.fangapp.backend.dto.catalog.CatalogResponse;
import kz.fangapp.backend.dto.catalog.CatalogResponse.Category;
import kz.fangapp.backend.dto.catalog.CatalogResponse.Loyalty;
import kz.fangapp.backend.dto.catalog.CatalogResponse.MenuItem;
import kz.fangapp.backend.dto.catalog.CatalogResponse.Section;
import kz.fangapp.backend.dto.catalog.CatalogResponse.Venue;
import kz.fangapp.backend.dto.catalog.CatalogResponse.WorkingDay;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** Reads the app catalog (venues with app_key, their sections and dishes) in three queries. */
@Service
public class CatalogService {

    private final JdbcTemplate jdbc;

    public CatalogService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public CatalogResponse fetchCatalog() {
        List<Category> categories = jdbc.query("""
            SELECT catalog_key, name_kk, name_ru, name_en, icon_url, emoji
            FROM categories
            WHERE cafe_id IS NULL AND catalog_key IS NOT NULL AND is_active
            ORDER BY sort_order
            """, (rs, i) -> new Category(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6)));

        Map<String, List<Section>> sections = new LinkedHashMap<>();
        jdbc.query("""
            SELECT c.cafe_id, c.id, c.name_kk, c.name_ru, c.name_en
            FROM categories c JOIN restaurants r ON r.id = c.cafe_id
            WHERE r.app_key IS NOT NULL AND c.is_active
            ORDER BY c.cafe_id, c.sort_order
            """, (ResultSet rs) -> {
            sections.computeIfAbsent(rs.getString(1), k -> new ArrayList<>())
                .add(new Section(rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5)));
        });

        Map<String, List<MenuItem>> items = new LinkedHashMap<>();
        jdbc.query("""
            SELECT m.cafe_id, m.id, m.category_id, m.category_key, m.name_kk, m.name_ru, m.name_en,
                   m.description_kk, m.description_ru, m.description_en, m.image_url, m.price, m.original_price,
                   m.rating, COALESCE(m.reviews_count, 0), m.is_popular, m.preparation_time, m.weight, m.options_enabled
            FROM menu_items m JOIN restaurants r ON r.id = m.cafe_id
            WHERE r.app_key IS NOT NULL AND m.is_available AND NOT m.is_stop_list
            ORDER BY m.cafe_id, m.sort_order
            """, (ResultSet rs) -> {
            items.computeIfAbsent(rs.getString(1), k -> new ArrayList<>()).add(new MenuItem(
                rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7),
                rs.getString(8), rs.getString(9), rs.getString(10), rs.getString(11), rs.getBigDecimal(12),
                rs.getBigDecimal(13), rs.getBigDecimal(14), rs.getInt(15), rs.getBoolean(16),
                (Integer) rs.getObject(17), rs.getString(18), rs.getBoolean(19)));
        });

        Map<String, List<WorkingDay>> hours = new LinkedHashMap<>();
        jdbc.query("""
            SELECT w.cafe_id, w.day_of_week, to_char(w.open_time, 'HH24:MI'), to_char(w.close_time, 'HH24:MI'), w.is_day_off
            FROM working_hours w JOIN restaurants r ON r.id = w.cafe_id
            WHERE r.app_key IS NOT NULL
            ORDER BY w.cafe_id, w.day_of_week
            """, (ResultSet rs) -> {
            hours.computeIfAbsent(rs.getString(1), k -> new ArrayList<>())
                .add(new WorkingDay(rs.getInt(2), rs.getString(3), rs.getString(4), rs.getBoolean(5)));
        });

        List<Venue> venues = jdbc.query("""
            SELECT r.id, r.app_key, COALESCE(r.name_ru, r.name_en, r.name_kk), r.rating, r.reviews_count, r.delivery_time_min,
                   r.delivery_time_max, r.cuisine_kk, r.cuisine_ru, r.cuisine_en, r.image_url, r.banner_url,
                   r.address, r.city, r.delivery_fee, r.free_delivery_threshold, r.is_open, r.app_tags, r.phone,
                   lp.accrual_percent, lp.max_redeem_percent, lp.inactivity_expiry_days
            FROM restaurants r
            LEFT JOIN loyalty_programs lp ON lp.restaurant_id = r.id AND lp.enabled
            WHERE r.app_key IS NOT NULL AND r.status = 'open'
            ORDER BY r.sort_order
            """, (rs, i) -> {
            String id = rs.getString(1);
            return new Venue(
                rs.getString(2), id, rs.getString(3), rs.getBigDecimal(4), rs.getInt(5),
                (Integer) rs.getObject(6), (Integer) rs.getObject(7), rs.getString(8),
                rs.getString(9), rs.getString(10), rs.getString(11), rs.getString(12), rs.getString(13),
                rs.getString(14), rs.getString(19), rs.getBigDecimal(15), rs.getBigDecimal(16), rs.getBoolean(17),
                strings(rs.getArray(18)), sections.getOrDefault(id, List.of()), items.getOrDefault(id, List.of()),
                hours.getOrDefault(id, List.of()),
                rs.getBigDecimal(20) == null ? null
                    : new Loyalty(rs.getBigDecimal(20), rs.getBigDecimal(21), rs.getInt(22)));
        });
        return new CatalogResponse(categories, venues);
    }

    private static List<String> strings(Array array) throws SQLException {
        return array == null ? List.of() : Arrays.asList((String[]) array.getArray());
    }
}
