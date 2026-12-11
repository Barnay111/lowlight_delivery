-- Adds "Паста", "Перекус" and "Айс Ти" categories to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_pasta uuid;
    cat_snacks uuid;
    cat_icetea uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Паста', 'Паста', 'Pasta', 9, true, true)
    RETURNING id INTO cat_pasta;

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Жеңіл тағамдар', 'Перекус', 'Snacks', 10, true, true)
    RETURNING id INTO cat_snacks;

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Мұзды шай', 'Айс Ти', 'Ice Tea', 11, true, true)
    RETURNING id INTO cat_icetea;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_pasta, 'Паста с морепродуктами', 3990, 1),
        (cafe, cat_pasta, 'Пенне с фрикадельками', 2990, 2),
        (cafe, cat_pasta, 'Паста с креветками', 2990, 3),
        (cafe, cat_pasta, 'Равиоли с морепродуктами', 3990, 4),
        (cafe, cat_pasta, 'Паста с курицей и грибами', 2790, 5),
        (cafe, cat_pasta, 'Паста болоньезе', 2790, 6),

        (cafe, cat_snacks, 'Сэндвич с курицей', 2490, 1),
        (cafe, cat_snacks, 'Сэндвич с семгой', 3490, 2),
        (cafe, cat_snacks, 'Сэндвич с колбасой', 2490, 3),
        (cafe, cat_snacks, 'Боул с курицей', 3190, 4),
        (cafe, cat_snacks, 'Боул с семгой', 3790, 5),
        (cafe, cat_snacks, 'Боул с креветками', 3590, 6),

        (cafe, cat_icetea, 'Ромашковый (0.5/1л)', 1190, 1),
        (cafe, cat_icetea, 'Ежевичная дымка (0.5/1л)', 1190, 2),
        (cafe, cat_icetea, 'Вишня-мандарин (0.5/1л)', 1190, 3);
END $$;
