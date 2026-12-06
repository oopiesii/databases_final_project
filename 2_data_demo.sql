--2_data_demo.sql
-- schema.sql -> 3_rules.sql -> 2_data_demo.sql
-- today is 2026-12-06 12:00 (fixed for same results)

SET TIME ZONE 'Europe/Kyiv';

INSERT INTO model (name, category) VALUES
    ('Aurora P3.9 Indoor Panel', 'led_panel'),    -- model 1
    ('Nova S100 Outdoor Screen', 'led_screen');   -- model 2

INSERT INTO model_unit (serial_number, model_id) VALUES
    ('AUR-001', 1), ('AUR-002', 1), ('AUR-003', 1),   -- unit 1, 2, 3
    ('NOV-001', 2), ('NOV-002', 2), ('NOV-003', 2);   -- unit 4, 5, 6

INSERT INTO customer (name, contact_phone) VALUES
    ('BrightStage Events',  '+380671234567'),   -- 1
    ('Kyiv Expo Solutions', '+380503456789'),   -- 2
    ('Lumen Media Group',   '+380937654321');   -- 3

INSERT INTO staff (full_name, role) VALUES
    ('Olena Kovalenko',  'coordinator'),   -- 1
    ('Andrii Melnyk',    'coordinator'),   -- 2
    ('Taras Bondarenko', 'warehouse'),     -- 3
    ('Iryna Shevchuk',   'technician');    -- 4

INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time) VALUES
    (1, 1, 'closed',    '2026-11-06 09:00', '2026-11-08 09:00'),   -- order 1
    (2, 2, 'closed',    '2026-11-19 10:00', '2026-11-23 10:00'),   -- order 2
    (3, 1, 'confirmed', '2026-12-12 08:00', '2026-12-13 08:00');   -- order 3

INSERT INTO order_item (order_id, model_id, quantity) VALUES
    (1, 1, 2),   -- orderitem 1: order 1, 2 Aurora
    (2, 2, 2),   -- orderitem 2: order 2, 2 Nova
    (2, 1, 1),   -- orderitem 3: order 2, 1 Aurora
    (3, 2, 1),   -- orderitem 4: order 3, 1 Nova
    (3, 1, 1);   -- orderitem 5: order 3, 1 Aurora

INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (1, 1, '[2026-11-06 09:00, 2026-11-08 11:00)'),   -- allocation 1: AUR-001
    (1, 2, '[2026-11-06 09:00, 2026-11-08 11:00)'),   -- allocation 2: AUR-002
    (2, 4, '[2026-11-19 10:00, 2026-11-23 12:00)'),   -- allocation 3: NOV-001
    (2, 5, '[2026-11-19 10:00, 2026-11-23 12:00)'),   -- allocation 4: NOV-002
    (3, 3, '[2026-11-19 10:00, 2026-11-23 12:00)'),   -- allocation 5: AUR-003
    (4, 6, '[2026-12-12 08:00, 2026-12-13 10:00)'),   -- allocation 6: NOV-003 (future)
    (5, 1, '[2026-12-12 08:00, 2026-12-13 10:00)');   -- allocation 7: AUR-001 (reapeted rent)

INSERT INTO handover (allocation_id, staff_id, handed_over_at, initial_condition) VALUES
    (1, 3, '2026-11-06 08:45', 'ok'),
    (2, 3, '2026-11-06 08:45', 'ok'),
    (3, 3, '2026-11-19 09:40', 'ok'),
    (4, 3, '2026-11-19 09:40', 'minor_wear'),
    (5, 3, '2026-11-19 09:40', 'ok');

INSERT INTO unit_return (allocation_id, staff_id, returned_at) VALUES
    (1, 3, '2026-11-08 08:30'),
    (2, 3, '2026-11-08 08:30'),
    (3, 3, '2026-11-23 09:20'),
    (4, 3, '2026-11-23 09:20'),
    (5, 3, '2026-11-23 09:20');

INSERT INTO inspection (allocation_id, technician_id, inspected_at, outcome) VALUES
    (1, 4, '2026-11-08 10:00', 'returned_ok'),
    (2, 4, '2026-11-08 10:00', 'returned_ok'),
    (3, 4, '2026-11-23 11:00', 'returned_ok'),
    (4, 4, '2026-11-23 11:00', 'damaged'),
    (5, 4, '2026-11-23 11:00', 'returned_ok');
    
UPDATE model_unit SET status = 'damaged' WHERE serial_number = 'NOV-002';