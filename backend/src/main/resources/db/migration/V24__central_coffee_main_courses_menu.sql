-- Adds "Вторые блюда" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_mains uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Екінші тағамдар', 'Вторые блюда', 'Main Courses', 8, true, true)
    RETURNING id INTO cat_mains;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_mains, 'Курица терияки', 3290, 1),
        (cafe, cat_mains, 'Шницель из конины', 3790, 2),
        (cafe, cat_mains, 'Бефстроганов с пюре', 3090, 3),
        (cafe, cat_mains, 'Курица Пармеджано', 3990, 4),
        (cafe, cat_mains, 'Медальоны из конины', 5990, 5),
        (cafe, cat_mains, 'Жареный рамен с курицей', 2890, 6),
        (cafe, cat_mains, 'Фрикасе с рисом', 3290, 7),
        (cafe, cat_mains, 'Блюда от Шефа', 4690, 8),
        (cafe, cat_mains, 'Молодые картофели по деревенски', 3490, 9),
        (cafe, cat_mains, 'Филе судака', 5990, 10);
END $$;
