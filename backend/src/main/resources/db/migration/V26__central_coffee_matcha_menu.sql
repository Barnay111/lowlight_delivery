-- Adds "Матча" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_matcha uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Матча', 'Матча', 'Matcha', 12, true, true)
    RETURNING id INTO cat_matcha;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_matcha, 'Matcha Mango', 2190, 1),
        (cafe, cat_matcha, 'Matcha Latte', 1890, 2),
        (cafe, cat_matcha, 'Matcha Iced Bumble', 1990, 3),
        (cafe, cat_matcha, 'Matcha Oreo', 1990, 4),
        (cafe, cat_matcha, 'Matcha Strawberry', 2190, 5);
END $$;
