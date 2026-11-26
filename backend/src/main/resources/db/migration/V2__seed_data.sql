insert into restaurants (id, name_kk, name_ru, name_en, description_ru, image_url, city, rating, latitude, longitude, delivery_time_min, delivery_time_max, delivery_fee, minimum_order, status, slug)
values (
    '11111111-1111-1111-1111-111111111111',
    'Mәzir Café',
    'Mәzir Кафе',
    'Mazir Cafe',
    'Демо-мейрамхана — Phase 1 смоук-тест үшін',
    'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4',
    'Алматы',
    4.7,
    43.238949,
    76.889709,
    20,
    40,
    500,
    3000,
    'open',
    'mazir-demo'
);

insert into categories (id, cafe_id, name_kk, name_ru, name_en, sort_order, home_visible, is_active)
values
    ('22222222-2222-2222-2222-222222222221', '11111111-1111-1111-1111-111111111111', 'Бургерлер', 'Бургеры', 'Burgers', 1, true, true),
    ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'Сусындар', 'Напитки', 'Drinks', 2, true, true);

insert into menu_items (id, cafe_id, category_id, name_kk, name_ru, name_en, description_ru, image_url, price, original_price, is_available, is_popular, is_stop_list, sort_order)
values
    ('33333333-3333-3333-3333-333333333331', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222221', 'Классикалық бургер', 'Классический бургер', 'Classic Burger', 'Говядина, сыр, свежие овощи', 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd', 2490, 2990, true, true, false, 1),
    ('33333333-3333-3333-3333-333333333332', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'Лимонад', 'Лимонад', 'Lemonade', 'Домашний лимонад', 'https://images.unsplash.com/photo-1621263764928-df1444c5e859', 990, null, true, false, false, 1);

insert into working_hours (cafe_id, day_of_week, open_time, close_time, is_day_off)
select '11111111-1111-1111-1111-111111111111', day, '09:00', '23:00', false
from generate_series(0, 6) as day;
