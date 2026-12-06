-- 3_concurrency.sql
-- Конкурентність: два координатори бронюють одну одиницю одночасно
-- Цей файл готує дані. Сам сценарій виконується вручну у двох вікнах psql (T1 і T2).
-- Запускати на чистій базі: schema.sql -> 3_rules.sql -> 3_concurrency.sql

INSERT INTO model (name, category) VALUES ('LED Panel 1x1', 'led_panel');

INSERT INTO model_unit (serial_number, model_id) VALUES ('LED-001', 1);

INSERT INTO customer (name, contact_phone) VALUES
    ('Agency1', '+380501233442'),
    ('Agency2', '+380501234567');

INSERT INTO staff (full_name, role) VALUES
    ('Olena', 'coordinator'),
    ('Marta', 'coordinator');

-- два замовлення на час, що перетинається, обидва хочуть LED-001
INSERT INTO rental_order (customer_id, coordinator_id, start_time, end_time) VALUES
    (1, 1, '2026-12-10 10:00', '2026-12-12 10:00'),
    (2, 2, '2026-12-11 10:00', '2026-12-13 10:00');

INSERT INTO order_item (order_id, model_id, quantity) VALUES
    (1, 1, 1),
    (2, 1, 1);


-- сценарій:
--
-- Вікно T1 (Olena, замовлення 1):
--   BEGIN;
--   INSERT INTO allocation (orderitem_id, unit_id, period)
--   VALUES (1, 1, '[2026-12-10 10:00, 2026-12-12 12:00)');
--
-- Вікно T2 (Marta, замовлення 2):
--   BEGIN;
--   INSERT INTO allocation (orderitem_id, unit_id, period)
--   VALUES (2, 1, '[2026-12-11 10:00, 2026-12-13 12:00)');
--   -> T2 зависає і чекає T1
--
-- Варіант А:  T1: COMMIT;    -> T2 отримує помилку exclusion constraint, T2: ROLLBACK;
-- Варіант Б:  T1: ROLLBACK;  -> INSERT у T2 проходить,                 T2: COMMIT;
--
-- Перевірка після кожного варіанту (у будь-якому вікні):
--   SELECT allocation_id, orderitem_id, unit_id, period, status FROM allocation;
--
-- Перед варіантом Б очистити бронювання:
--   DELETE FROM allocation;