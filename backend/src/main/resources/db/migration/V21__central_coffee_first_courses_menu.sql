-- Adds "Первые блюда" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_soups uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Бірінші тағамдар', 'Первые блюда', 'First Courses', 5, true, true)
    RETURNING id INTO cat_soups;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_soups, 'Солянка', 2890, 1),
        (cafe, cat_soups, 'Тыквенный крем суп', 2390, 2),
        (cafe, cat_soups, 'Чечевичный крем суп', 2490, 3),
        (cafe, cat_soups, 'Домашняя лапша с курицей', 1690, 4),
        (cafe, cat_soups, 'Рамен с курицей', 2690, 5),
        (cafe, cat_soups, 'Рамен с говядиной', 2990, 6),
        (cafe, cat_soups, 'Рамен с сыром', 3090, 7);
END $$;
