-- Seeds a real menu for "KFC Kyzylorda Aray" (added restaurant-only in V9). Discount
-- badges and "Акциялар"/"Таңдаулылар" grid sections are computed client-side from
-- price/original_price and is_popular — see MenuItem.discountBadge and
-- RestaurantDetailViewModel.discountedItems/popularItems — so this only seeds the
-- underlying price/rating data, not a redundant "Промо акции" category duplicating
-- the same items under another name.
UPDATE restaurants
SET rating = 4.6,
    delivery_time_min = 20,
    delivery_time_max = 30,
    delivery_fee = 499
WHERE slug = 'kfc-kyzylorda-aray';

DO $$
DECLARE
    cafe uuid;
    cat_promo uuid;
    cat_popular uuid;
    cat_new uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'kfc-kyzylorda-aray';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Акциялар', 'Акции', 'Deals', 1, true, true)
    RETURNING id INTO cat_promo;

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Таңдаулылар', 'Выбор пользователей', 'User''s picks', 2, true, true)
    RETURNING id INTO cat_popular;

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Жаңалықтар', 'Новинки', 'New', 3, true, true)
    RETURNING id INTO cat_new;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, original_price, rating_percentage, reviews_count, is_popular, sort_order)
    VALUES
        (cafe, cat_promo, 'Сытно & Выгодно #2', 2190, 2800, 100, 6, false, 1),
        (cafe, cat_promo, 'Сытно & Выгодно #4', 1490, 2050, null, null, false, 2),
        (cafe, cat_promo, 'Сытно & Выгодно #5', 1690, 2750, 100, 3, false, 3),
        (cafe, cat_promo, 'Лето Бокс #1', 7190, 11380, null, null, false, 4),
        (cafe, cat_promo, 'Лето Бокс #2', 7190, 10180, 100, 4, false, 5),
        (cafe, cat_promo, 'Лето Бокс #3', 7490, 10860, null, null, false, 6),
        (cafe, cat_promo, 'Лето Бокс #4', 10290, 12380, null, null, false, 7),

        (cafe, cat_popular, 'Картофель фри большой', 850, null, 100, 4, true, 1),
        (cafe, cat_popular, 'Сытно & Выгодно #1', 2550, null, 83, 6, true, 2),
        (cafe, cat_popular, 'Сытно & Выгодно #3', 2890, null, null, null, true, 3),
        (cafe, cat_popular, 'Баскет фри', 1450, null, 100, 3, true, 4),
        (cafe, cat_popular, 'Чизбургер Бокс', 3650, null, null, null, true, 5),

        (cafe, cat_new, 'Байтсы в азиатском соусе', 2190, null, null, null, false, 1),
        (cafe, cat_new, '2 крыла в соусе', 1340, null, null, null, false, 2),
        (cafe, cat_new, '4 крыла в соусе', 2440, null, null, null, false, 3),
        (cafe, cat_new, 'Баскет 6 крыльев в соусе', 3590, null, null, null, false, 4);
END $$;
