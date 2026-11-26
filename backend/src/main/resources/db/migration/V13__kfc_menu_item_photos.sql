-- V11 seeded KFC Kyzylorda Aray's menu without photos (the ТЗ that supplied it had
-- no per-item images, only prices/discounts/ratings). Fills image_url with stock
-- photos grouped by dish shape — combo box, fries, or wings — same "reuse a generic
-- Unsplash shot" approach V9 already used for restaurant banners.
UPDATE menu_items SET image_url = 'https://images.unsplash.com/photo-1657934787560-cbecc866430a'
WHERE cafe_id = (SELECT id FROM restaurants WHERE slug = 'kfc-kyzylorda-aray')
  AND name_ru IN (
    'Сытно & Выгодно #1', 'Сытно & Выгодно #2', 'Сытно & Выгодно #3', 'Сытно & Выгодно #4', 'Сытно & Выгодно #5',
    'Лето Бокс #1', 'Лето Бокс #2', 'Лето Бокс #3', 'Лето Бокс #4',
    'Чизбургер Бокс'
  );

UPDATE menu_items SET image_url = 'https://images.unsplash.com/photo-1630384060421-cb20d0e0649d'
WHERE cafe_id = (SELECT id FROM restaurants WHERE slug = 'kfc-kyzylorda-aray')
  AND name_ru IN ('Картофель фри большой', 'Баскет фри');

UPDATE menu_items SET image_url = 'https://images.unsplash.com/photo-1578875858391-50798bc2ffee'
WHERE cafe_id = (SELECT id FROM restaurants WHERE slug = 'kfc-kyzylorda-aray')
  AND name_ru IN ('Байтсы в азиатском соусе', '2 крыла в соусе', '4 крыла в соусе', 'Баскет 6 крыльев в соусе');
