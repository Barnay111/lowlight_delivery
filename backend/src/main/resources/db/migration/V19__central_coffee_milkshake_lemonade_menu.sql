-- Adds "Milk Shake" and "Лимонад и Фреш" categories to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_shake uuid;
    cat_lemonade uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Milk Shake', 'Milk Shake', 'Milk Shake', 2, true, true)
    RETURNING id INTO cat_shake;

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Лимонад және Фреш', 'Лимонад и Фреш', 'Lemonade & Fresh', 3, true, true)
    RETURNING id INTO cat_lemonade;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_shake, 'Milkshake M&Ms', 1890, 1),
        (cafe, cat_shake, 'Milkshake Oreo', 1890, 2),
        (cafe, cat_shake, 'Milkshake Сникерс', 1890, 3),
        (cafe, cat_shake, 'Milkshake Банановый', 1590, 4),
        (cafe, cat_shake, 'Milkshake Ванильный', 1590, 5),
        (cafe, cat_shake, 'Milkshake Клубничный', 1590, 6),

        (cafe, cat_lemonade, 'Мохито', 2390, 1),
        (cafe, cat_lemonade, 'Манго-Маракуйя', 2390, 2),
        (cafe, cat_lemonade, 'Мохито-Вишня', 2390, 3),
        (cafe, cat_lemonade, 'Облепиха-Апельсин', 2390, 4),
        (cafe, cat_lemonade, 'Клубника-Киви', 2390, 5),
        (cafe, cat_lemonade, 'Киви-Лайм', 2390, 6),
        (cafe, cat_lemonade, 'Бузина-Цитрус', 2390, 7),
        (cafe, cat_lemonade, 'Фреш апельсиновый', 1690, 8),
        (cafe, cat_lemonade, 'Фреш яблоко-груша', 1690, 9);
END $$;
