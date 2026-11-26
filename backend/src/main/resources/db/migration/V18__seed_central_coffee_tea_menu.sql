-- Adds "Central Coffee" (Kyzylorda, Central Square) with its "Чай" menu category.
INSERT INTO restaurants (
    name_kk, name_ru, name_en, address, city, latitude, longitude,
    status, slug, cuisine_tags
) VALUES (
    'Central Coffee', 'Central Coffee', 'Central Coffee',
    'Центральная площадь, 29, Кызылорда', 'Қызылорда', 44.8528, 65.5092,
    'open', 'central-coffee', ARRAY['Кофе']
);

DO $$
DECLARE
    cafe uuid;
    cat_tea uuid;
BEGIN
    SELECT id INTO cafe FROM restaurants WHERE slug = 'central-coffee';

    INSERT INTO categories (cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
    VALUES (cafe, 'Шай', 'Чай', 'Tea', 1, true, true)
    RETURNING id INTO cat_tea;

    INSERT INTO menu_items (cafe_id, category_id, name_ru, description_ru, price, sort_order)
    VALUES
        (cafe, cat_tea, 'Чай Клюква-Клубника', 'клубника, клюква, клубника сироп, каркаде, мята', 1990, 1),
        (cafe, cat_tea, 'Чай Груша-корица', 'груша, корица, сироп корица, сироп груша', 1990, 2),
        (cafe, cat_tea, 'Чай Марокканский', 'апельсин, лайм, гвоздика, корица, бадьян, мята', 1990, 3),
        (cafe, cat_tea, 'Чай Облепиховый', 'облепиха, апельсин, мята, мед, черный чай', 1990, 4),
        (cafe, cat_tea, 'Чай Ташкентский', 'апельсин, лимон, мед, мята, черный и зеленый чай', 1390, 5),
        (cafe, cat_tea, 'Чай Горный дуэт', 'ромашка, тимьян, лайм, мед, гвоздика, бадьян', 1890, 6),
        (cafe, cat_tea, 'Чай Фруктовый', 'манго сироп, яблоко, груша, апельсин, чай черный, мята', 1990, 7),
        (cafe, cat_tea, 'Чай Имбирный', 'имбирь, мята, апельсин, мед, зеленый чай', 1990, 8),
        (cafe, cat_tea, 'Чай Ягодный (0,4/1л)', 'чёрный чай, клубника, малина, смородина', 990, 9),
        (cafe, cat_tea, 'Чай Зеленый (0,4/1л)', null, 990, 10),
        (cafe, cat_tea, 'Чай Черный (0,4/1л)', null, 990, 11),
        (cafe, cat_tea, 'Карак чай', null, 2290, 12),
        (cafe, cat_tea, 'Тары чай', null, 1290, 13);
END $$;
