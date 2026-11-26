-- Adds "Завтраки" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_breakfast uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Таңғы ас', 'Завтраки', 'Breakfast', 4, true, true)
    RETURNING id INTO cat_breakfast;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_breakfast, 'Английский завтрак', 2690, 1),
        (cafe, cat_breakfast, 'Французский завтрак с вяленой грудкой', 2590, 2),
        (cafe, cat_breakfast, 'Турецкий завтрак', 2890, 3),
        (cafe, cat_breakfast, 'Брускетта с лососем и яйцом пашот', 3090, 4),
        (cafe, cat_breakfast, 'Завтрак Шеф повара', 2890, 5),
        (cafe, cat_breakfast, 'Шакшука с брынзой', 2790, 6),
        (cafe, cat_breakfast, 'Оладушки с икрой', 2790, 7),
        (cafe, cat_breakfast, 'Сырники с маком', 1690, 8),
        (cafe, cat_breakfast, 'Тыквенные панкейки', 1790, 9),
        (cafe, cat_breakfast, 'Легкий завтрак с овсянкой и бананом', 1790, 10),
        (cafe, cat_breakfast, 'Блинная паста', 1890, 11);
END $$;
