-- Adds "Пицца" category to Central Coffee (see V18).
DO $$
DECLARE
    cafe uuid;
    cat_pizza uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Пицца', 'Пицца', 'Pizza', 7, true, true)
    RETURNING id INTO cat_pizza;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, price, sort_order)
    VALUES
        (cafe, cat_pizza, 'Пицца Маргарита', 2490, 1),
        (cafe, cat_pizza, 'Пицца Пепперони', 2590, 2),
        (cafe, cat_pizza, 'Пицца 4 сезона', 2790, 3),
        (cafe, cat_pizza, 'Пицца 4 сыра', 2890, 4),
        (cafe, cat_pizza, 'Пицца курица с грибами', 2890, 5),
        (cafe, cat_pizza, 'Пицца Болоньезе', 2790, 6),
        (cafe, cat_pizza, 'Пицца Мексиканская(курицей)', 2790, 7),
        (cafe, cat_pizza, 'Пицца с томатами с сыром страчателла', 2790, 8),
        (cafe, cat_pizza, 'Хычины с брынзой', 2390, 9),
        (cafe, cat_pizza, 'Хычины с брынзой и зеленью', 2490, 10),
        (cafe, cat_pizza, 'Хачапури по Аджарски', 2590, 11),
        (cafe, cat_pizza, 'Хачапури с фаршем', 2790, 12),
        (cafe, cat_pizza, 'Пиде с фаршем', 2290, 13),
        (cafe, cat_pizza, 'Детский пиде', 2190, 14);
END $$;
