-- V32: Seed owner account for Mәzir Boss and Restaurant Dashboard
INSERT INTO clients (
    id, email, password_hash, full_name, phone, role, is_anonymous
) VALUES (
    '00000000-0000-0000-0000-000000000001',
    'owner@mazir-demo.kz',
    '$2a$10$AfRe/03HuPfYDnRXlHzVOunnHGVrIm4BMDZ3uYYDtZIUTuHTQfJoG',
    'Владелец Ресторана',
    '+77010000001',
    'owner',
    FALSE
)
ON CONFLICT (email) DO UPDATE SET
    role = 'owner',
    full_name = 'Владелец Ресторана',
    password_hash = '$2a$10$AfRe/03HuPfYDnRXlHzVOunnHGVrIm4BMDZ3uYYDtZIUTuHTQfJoG';

-- Link demo restaurant to this owner using the actual UUID from clients table
UPDATE restaurants
SET owner_id = (SELECT id FROM clients WHERE email = 'owner@mazir-demo.kz' LIMIT 1)
WHERE id = '11111111-1111-1111-1111-111111111111' OR slug = 'mazir-demo';
