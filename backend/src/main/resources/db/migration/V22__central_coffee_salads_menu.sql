-- Adds "Салаты" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_salads uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Салаттар', 'Салаты', 'Salads', 6, true, true)
    RETURNING id INTO cat_salads;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_salads, 'Теплый салат из конины', 3290, 1),
        (cafe, cat_salads, 'Хрустящий баклажан', 2590, 2),
        (cafe, cat_salads, 'Салат с креветками с тыквенным пюре', 3690, 3),
        (cafe, cat_salads, 'Салат нежной сёмгой', 2890, 4),
        (cafe, cat_salads, 'Греческий', 2590, 5),
        (cafe, cat_salads, 'Малибу', 2790, 6),
        (cafe, cat_salads, 'Нежный салат с свеклой', 2590, 7),
        (cafe, cat_salads, 'Салат Шабандоз', 3490, 8);
END $$;
