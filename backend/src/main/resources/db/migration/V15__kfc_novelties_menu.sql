-- Fills out KFC Kyzylorda Aray's "Новинки" category: V11 only seeded the original 4
-- wings/bites items there. Adds the Шефбургер/Шеф Тауэр burger family (plain / Комбо L
-- / Бокс variants, each tagged "ЖАҢА НОВИНКА"), three more wings baskets, and Мега
-- Твистер (seeded unavailable — "Будет позже" per the ТЗ).
DO $$
DECLARE
    cafe uuid;
    cat_new uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'kfc-kyzylorda-aray';
    SELECT id INTO cat_new FROM categories WHERE cafe_id = cafe AND name_ru = 'Новинки';

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, image_url, tag_badge, is_available, sort_order)
    VALUES
        (cafe, cat_new, 'Баскет 12 крыльев в соусе', 6390, 'https://images.unsplash.com/photo-1578875858391-50798bc2ffee', null, true, 5),
        (cafe, cat_new, 'Баскет 18 крыльев в соусе', 9290, 'https://images.unsplash.com/photo-1578875858391-50798bc2ffee', null, true, 6),
        (cafe, cat_new, 'Баскет 24 крыльев в соусе', 11590, 'https://images.unsplash.com/photo-1578875858391-50798bc2ffee', null, true, 7),

        (cafe, cat_new, 'Шефбургер', 2140, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 8),
        (cafe, cat_new, 'Шефбургер Комбо L', 3340, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 9),
        (cafe, cat_new, 'Шефбургер Бокс', 3940, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 10),

        (cafe, cat_new, 'Шеф Тауэр', 2740, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 11),
        (cafe, cat_new, 'Шеф Тауэр Комбо L', 3940, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 12),
        (cafe, cat_new, 'Шеф Тауэр Бокс', 4540, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 13),

        (cafe, cat_new, 'Дабл Шефбургер', 2940, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 14),
        (cafe, cat_new, 'Дабл Шефбургер Комбо L', 4140, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 15),
        (cafe, cat_new, 'Дабл Шефбургер Бокс', 4740, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 16),

        (cafe, cat_new, 'Шефбургер Делюкс', 2340, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 17),
        (cafe, cat_new, 'Шефбургер Делюкс Комбо L', 3540, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 18),
        (cafe, cat_new, 'Шефбургер Делюкс Бокс', 4140, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 19),

        (cafe, cat_new, 'Шефбургер Баффало', 2140, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 20),
        (cafe, cat_new, 'Шефбургер Баффало Комбо L', 3340, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 21),
        (cafe, cat_new, 'Шефбургер Баффало Бокс', 3940, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 22),

        (cafe, cat_new, 'Шефбургер Делюкс Баффало', 2340, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 23),
        (cafe, cat_new, 'Шефбургер Делюкс Баффало Комбо L', 3540, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 24),
        (cafe, cat_new, 'Шефбургер Делюкс Баффало Бокс', 4140, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 25),

        (cafe, cat_new, 'Шеф Тауэр Баффало', 2740, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 26),
        (cafe, cat_new, 'Шеф Тауэр Баффало Комбо L', 3940, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 27),
        (cafe, cat_new, 'Шеф Тауэр Баффало Бокс', 4540, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 28),

        (cafe, cat_new, 'Дабл Шефбургер Баффало', 2940, 'https://images.unsplash.com/photo-1637710847214-f91d99669e18', 'ЖАҢА НОВИНКА', true, 29),
        (cafe, cat_new, 'Дабл Шефбургер Баффало Комбо L', 4140, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 30),
        (cafe, cat_new, 'Дабл Шефбургер Баффало Бокс', 4740, 'https://images.unsplash.com/photo-1657934787560-cbecc866430a', 'ЖАҢА НОВИНКА', true, 31),

        (cafe, cat_new, 'Мега Твистер', 2850, 'https://images.unsplash.com/photo-1671572579845-52270341950f', null, false, 32);
END $$;
