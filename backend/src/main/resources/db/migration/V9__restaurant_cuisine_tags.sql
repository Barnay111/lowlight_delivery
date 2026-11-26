-- Restaurant list filter chips (see ТЗ: раздел «Рестораны»). Distinct from `categories`,
-- which tags menu items *within* one cafe — these tag the restaurant itself for the
-- top-level cuisine filter row on the restaurant list screen.
ALTER TABLE restaurants ADD COLUMN cuisine_tags text[] NOT NULL DEFAULT '{}';

CREATE INDEX idx_restaurants_cuisine_tags ON restaurants USING gin (cuisine_tags);

UPDATE restaurants SET cuisine_tags = ARRAY['Бургеры'] WHERE slug = 'mazir-demo';

INSERT INTO restaurants (
    name_ru, name_kk, name_en, image_url, city, rating,
    delivery_time_min, delivery_time_max, delivery_fee, minimum_order,
    status, slug, cuisine_tags
) VALUES
    ('Salam Bro', 'Salam Bro', 'Salam Bro',
     'https://images.unsplash.com/photo-1568901346375-23c9450c58cd', 'Алматы', 4.7,
     15, 30, 400, 2000, 'open', 'salam-bro', ARRAY['Бургеры', 'Фастфуд']),

    ('Burger King', 'Burger King', 'Burger King',
     'https://images.unsplash.com/photo-1571091718767-18b5b1457add', 'Алматы', 4.5,
     20, 35, 500, 2500, 'open', 'burger-king', ARRAY['Бургеры', 'Фастфуд', 'Комбо', 'Халяль']),

    ('KFC Kyzylorda Aray', 'KFC Kyzylorda Aray', 'KFC Kyzylorda Aray',
     'https://images.unsplash.com/photo-1626082927389-6cd097cdc6ec', 'Қызылорда', 4.7,
     20, 40, 500, 2000, 'open', 'kfc-kyzylorda-aray', ARRAY['Фастфуд', 'Комбо', 'Халяль']),

    ('Lavash бейрути', 'Lavash beiruti', 'Lavash Beiruti',
     'https://images.unsplash.com/photo-1633321702518-7feccafb94d5', 'Алматы', 4.3,
     15, 25, 350, 1500, 'open', 'lavash-beiruti', ARRAY['Донер', 'Фастфуд']),

    ('Doner King Family', 'Doner King Family', 'Doner King Family',
     'https://images.unsplash.com/photo-1529006557810-274b9b2fc783', 'Алматы', 4.6,
     20, 35, 400, 2000, 'open', 'doner-king-family', ARRAY['Донер', 'Пицца', 'Суши']),

    ('Dudu Chicken', 'Dudu Chicken', 'Dudu Chicken',
     'https://images.unsplash.com/photo-1562967914-608f82629710', 'Алматы', 4.5,
     20, 35, 450, 2000, 'open', 'dudu-chicken', ARRAY['Фастфуд', 'Комбо']),

    ('Parapa Pizza Aray City', 'Parapa Pizza Aray City', 'Parapa Pizza Aray City',
     'https://images.unsplash.com/photo-1513104890138-7c749659a591', 'Қызылорда', 4.6,
     25, 45, 500, 2500, 'open', 'parapa-pizza-aray-city', ARRAY['Пицца']);

-- Every day, 10:00-23:00 — enough for the "open/closes at" badge on the list card to
-- have something real to compute against.
INSERT INTO working_hours (cafe_id, day_of_week, open_time, close_time, is_day_off)
SELECT r.id, day, '10:00', '23:00', false
FROM restaurants r
CROSS JOIN generate_series(0, 6) AS day
WHERE r.slug IN (
    'salam-bro', 'burger-king', 'kfc-kyzylorda-aray', 'lavash-beiruti',
    'doner-king-family', 'dudu-chicken', 'parapa-pizza-aray-city'
);
