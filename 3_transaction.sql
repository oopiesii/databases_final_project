-- 3_transaction.sql
-- Транзакція: підтвердження замовлення
-- Запускати на чистій базі: schema.sql -> 3_rules.sql -> 3_transaction.sql
--
-- Підтвердження = змінити статус замовлення на confirmed
--                 + закріпити за ним усі одиниці (allocation).
-- Це має пройти разом: підтверджене замовлення без одиниць
-- або лише з частиною одиниць - неправильний стан.


-- тестові дані

INSERT INTO model (name, category) VALUES
    ('LED Panel 1x1', 'led_panel');

INSERT INTO model_unit (serial_number, model_id) VALUES
    ('LED-001', 1),   -- unit 1
    ('LED-002', 1),   -- unit 2
    ('LED-003', 1);   -- unit 3

INSERT INTO customer (name, contact_phone) VALUES
    ('Agency1', '+380501233442'),
    ('Agency2', '+380501234567');

INSERT INTO staff (full_name, role) VALUES
    ('Olena', 'coordinator'),
    ('Marta', 'coordinator');

-- замовлення 1: 2 панелі на 10.12 - 12.12
-- замовлення 2: 2 панелі на 11.12 - 13.12 (перетинається з першим)
INSERT INTO rental_order (customer_id, coordinator_id, start_time, end_time) VALUES
    (1, 1, '2026-12-10 10:20', '2026-12-12 10:30'),
    (2, 2, '2026-12-11 10:20', '2026-12-13 10:35');

INSERT INTO order_item (order_id, model_id, quantity) VALUES
    (1, 1, 2),
    (2, 1, 2);


\echo
\echo ===== 1. Успішне підтвердження (COMMIT) =====

\echo -- стан ДО
SELECT order_id, status FROM rental_order WHERE order_id = 1;
SELECT count(*) AS allocations FROM allocation a
JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
WHERE oi.order_id = 1;

BEGIN;

-- блокуємо рядок замовлення, щоб його не підтвердив хтось інший паралельно
SELECT order_id, status FROM rental_order WHERE order_id = 1 FOR UPDATE;

UPDATE rental_order
SET status = 'confirmed'
WHERE order_id = 1 AND status = 'requested';

-- LED-001 і LED-002, період = оренда + 2 години буфера
INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (1, 1, '[2026-12-10 10:20, 2026-12-12 12:30)'),
    (1, 2, '[2026-12-10 10:20, 2026-12-12 12:30)');

COMMIT;

\echo -- стан ПІСЛЯ: замовлення confirmed, 2 одиниці
SELECT order_id, status FROM rental_order WHERE order_id = 1;
SELECT a.allocation_id, mu.serial_number, a.period, a.status
FROM allocation a
JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
JOIN model_unit mu ON mu.unit_id = a.unit_id
WHERE oi.order_id = 1;


\echo
\echo ===== 2. Невдале підтвердження (ROLLBACK) =====
\echo -- замовлення 2 хоче LED-003 (вільна) і LED-001 (вже зайнята замовленням 1)

\echo -- стан ДО
SELECT order_id, status FROM rental_order WHERE order_id = 2;
SELECT count(*) AS allocations FROM allocation a
JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
WHERE oi.order_id = 2;

BEGIN;

SELECT order_id, status FROM rental_order WHERE order_id = 2 FOR UPDATE;

UPDATE rental_order
SET status = 'confirmed'
WHERE order_id = 2 AND status = 'requested';

\echo -- LED-003 вільна -> вставка проходить
INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (2, 3, '[2026-12-11 10:20, 2026-12-13 12:35)');

\echo -- LED-001 зайнята -> помилка R1
INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (2, 1, '[2026-12-11 10:20, 2026-12-13 12:35)');

ROLLBACK;

\echo -- стан ПІСЛЯ: замовлення досі requested, жодної одиниці (навіть LED-003)
SELECT order_id, status FROM rental_order WHERE order_id = 2;
SELECT count(*) AS allocations FROM allocation a
JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
WHERE oi.order_id = 2;
SELECT count(*) AS led003_allocations FROM allocation WHERE unit_id = 3;