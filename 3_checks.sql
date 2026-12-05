-- 3_checks.sql
-- Перевірки правил R1, R2, R2b, R3, R4
-- Запускати на чистій базі: schema.sql -> 3_rules.sql -> 3_checks.sql


-- тестові дані

INSERT INTO model (name, category) VALUES ('LED Panel 1x1', 'led_panel');

INSERT INTO model_unit (serial_number, model_id, status) VALUES
    ('LED-001', 1, 'available'),   -- unit 1
    ('LED-002', 1, 'available'),   -- unit 2
    ('LED-003', 1, 'damaged'),     -- unit 3
    ('LED-004', 1, 'lost');        -- unit 4

INSERT INTO customer (name, contact_phone) VALUES
    ('Agency1', '+380501233442'),
    ('Agency2', '+380501234567');

INSERT INTO staff (full_name, role) VALUES
    ('Olena', 'coordinator'),   -- 1
    ('Marta', 'coordinator'),   -- 2
    ('Ivan',  'warehouse'),     -- 3
    ('Maria', 'technician');    -- 4

-- замовлення 1: 10.12 10:00 - 12.12 10:00 (з буфером до 12:00)
-- замовлення 2: перетинається з першим
-- замовлення 3: починається рівно о 12:00 12.12
-- замовлення 4: починається о 11:59 12.12 (ще в буфері)
INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time) VALUES
    (1, 1, 'confirmed', '2026-12-10 10:00', '2026-12-12 10:00'),
    (2, 2, 'confirmed', '2026-12-11 10:00', '2026-12-13 10:00'),
    (2, 2, 'confirmed', '2026-12-12 12:00', '2026-12-14 10:00'),
    (2, 2, 'confirmed', '2026-12-12 11:59', '2026-12-14 10:00');

INSERT INTO order_item (order_id, model_id, quantity) VALUES
    (1, 1, 2),
    (2, 1, 1),
    (3, 1, 1),
    (4, 1, 1);

-- замовлення 1 бронює LED-001 і LED-002 (allocation 1 і 2)
INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (1, 1, '[2026-12-10 10:00, 2026-12-12 12:00)'),
    (1, 2, '[2026-12-10 10:00, 2026-12-12 12:00)');


\echo
\echo ===== R1: перетин бронювань (EXCLUDE) =====

\echo -- 1.1 LED-001 на замовлення 2, час перетинається -> має бути помилка
INSERT INTO allocation (orderitem_id, unit_id, period)
VALUES (2, 1, '[2026-12-11 10:00, 2026-12-13 12:00)');

\echo -- 1.2 LED-001 на замовлення 3 з 12:00 -> має пройти
INSERT INTO allocation (orderitem_id, unit_id, period)
VALUES (3, 1, '[2026-12-12 12:00, 2026-12-14 12:00)');

\echo -- 1.3 LED-002 на замовлення 4 з 11:59 -> має бути помилка
INSERT INTO allocation (orderitem_id, unit_id, period)
VALUES (4, 2, '[2026-12-12 11:59, 2026-12-14 12:00)');

\echo -- стан: у LED-001 дві брони, у LED-002 одна
SELECT allocation_id, unit_id, period, status
FROM allocation
ORDER BY unit_id, period;

\echo -- 1.4 скасована бронь не блокує одиницю -> має пройти (потім відкочуємо)
BEGIN;
UPDATE allocation SET status = 'cancelled' WHERE allocation_id = 2;
INSERT INTO allocation (orderitem_id, unit_id, period)
VALUES (4, 2, '[2026-12-12 11:59, 2026-12-14 12:00)');
ROLLBACK;


\echo
\echo ===== R2: бронювання тільки справної одиниці =====

\echo -- 2.1 бронюємо LED-003 (damaged) -> INSERT 0 0
BEGIN;
SELECT unit_id, status FROM model_unit WHERE unit_id = 3 FOR UPDATE;
INSERT INTO allocation (orderitem_id, unit_id, period)
SELECT 2, unit_id, '[2026-12-11 10:00, 2026-12-13 12:00)'
FROM model_unit
WHERE unit_id = 3 AND status = 'available'
RETURNING allocation_id;
COMMIT;

\echo -- 2.2 бронюємо LED-004 (lost) -> INSERT 0 0
BEGIN;
SELECT unit_id, status FROM model_unit WHERE unit_id = 4 FOR UPDATE;
INSERT INTO allocation (orderitem_id, unit_id, period)
SELECT 2, unit_id, '[2026-12-11 10:00, 2026-12-13 12:00)'
FROM model_unit
WHERE unit_id = 4 AND status = 'available'
RETURNING allocation_id;
COMMIT;

\echo -- стан: на LED-003 і LED-004 броней немає
SELECT count(*) AS bad_allocations
FROM allocation
WHERE unit_id IN (3, 4);


\echo
\echo ===== R3 + R2b: повернення, інспекція, закриття =====

-- видаємо обидві одиниці замовлення 1
UPDATE rental_order SET status = 'picked_up' WHERE order_id = 1;

INSERT INTO handover (allocation_id, staff_id, handed_over_at, initial_condition) VALUES
    (1, 3, '2026-12-10 10:05', 'ok'),
    (2, 3, '2026-12-10 10:05', 'minor_wear');

-- повернули тільки LED-001, вона ціла
INSERT INTO unit_return (allocation_id, staff_id, returned_at) VALUES
    (1, 3, '2026-12-12 09:30');

INSERT INTO inspection (allocation_id, technician_id, inspected_at, outcome) VALUES
    (1, 4, '2026-12-12 10:00', 'returned_ok');

\echo -- 3.1 закриваємо замовлення, а LED-002 ще без інспекції -> UPDATE 0
UPDATE rental_order o
SET status = 'closed'
WHERE o.order_id = 1
  AND NOT EXISTS (
      SELECT 1
      FROM handover h
      JOIN allocation a ON a.allocation_id = h.allocation_id
      JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
      WHERE oi.order_id = o.order_id
        AND NOT EXISTS (SELECT 1 FROM inspection i WHERE i.allocation_id = h.allocation_id)
  )
RETURNING order_id, status;

\echo -- стан: замовлення досі picked_up
SELECT order_id, status FROM rental_order WHERE order_id = 1;

\echo -- 2b LED-002 повернули пошкодженою -> інспекція і статус damaged одним запитом
INSERT INTO unit_return (allocation_id, staff_id, returned_at) VALUES
    (2, 3, '2026-12-12 11:00');

WITH new_inspection AS (
    INSERT INTO inspection (allocation_id, technician_id, inspected_at, outcome)
    VALUES (2, 4, '2026-12-12 12:00', 'damaged')
    RETURNING allocation_id, outcome
)
UPDATE model_unit mu
SET status = ni.outcome
FROM new_inspection ni
JOIN allocation a ON a.allocation_id = ni.allocation_id
WHERE mu.unit_id = a.unit_id
  AND ni.outcome IN ('damaged', 'lost')
RETURNING mu.unit_id, mu.status;

\echo -- стан: LED-001 available, LED-002 damaged
SELECT unit_id, serial_number, status FROM model_unit WHERE unit_id IN (1, 2);

\echo -- 2b + R2 бронюємо пошкоджену LED-002 на інші дати -> INSERT 0 0
BEGIN;
SELECT unit_id, status FROM model_unit WHERE unit_id = 2 FOR UPDATE;
INSERT INTO allocation (orderitem_id, unit_id, period)
SELECT 3, unit_id, '[2026-12-20 10:00, 2026-12-21 12:00)'
FROM model_unit
WHERE unit_id = 2 AND status = 'available'
RETURNING allocation_id;
COMMIT;

\echo -- 3.2 тепер усі одиниці проінспектовані -> UPDATE 1, closed
UPDATE rental_order o
SET status = 'closed'
WHERE o.order_id = 1
  AND NOT EXISTS (
      SELECT 1
      FROM handover h
      JOIN allocation a ON a.allocation_id = h.allocation_id
      JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
      WHERE oi.order_id = o.order_id
        AND NOT EXISTS (SELECT 1 FROM inspection i WHERE i.allocation_id = h.allocation_id)
  )
RETURNING order_id, status;


\echo
\echo ===== R4: повернення (PK + FK) =====

\echo -- 4.1 повертаємо LED-001 ще раз -> має бути помилка duplicate key
INSERT INTO unit_return (allocation_id, staff_id, returned_at) VALUES
    (1, 3, '2026-12-12 15:00');

\echo -- 4.2 повертаємо одиницю, яку не видавали (замовлення 3) -> має бути помилка foreign key
INSERT INTO unit_return (allocation_id, staff_id, returned_at)
SELECT allocation_id, 3, '2026-12-14 09:00'
FROM allocation
WHERE orderitem_id = 3;

\echo -- стан: повернень рівно 2
SELECT count(*) AS returns_total FROM unit_return;