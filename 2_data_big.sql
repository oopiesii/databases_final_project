-- 2_data_big.sql
-- schema.sql -> 3_rules.sql -> 2_data_demo.sql -> 2_process.sql -> 2_data_big.sql
-- 1 000 units * 64 weeks, 50% chance per week -> approx 32 000 orders/allocations

SET TIME ZONE 'Europe/Kyiv';
SELECT setseed(0.45);

INSERT INTO model (name, category)
SELECT 'Model ' || g, 'led_panel' FROM generate_series(1, 10) AS g;

INSERT INTO model_unit (serial_number, model_id)
SELECT 'GEN-' || g, m.model_id
FROM generate_series(1, 1000) AS g
JOIN model m ON m.name = 'Model ' || (1 + g % 10);

INSERT INTO customer (name, contact_phone)
SELECT 'Client ' || g, '+38067' || lpad(g::text, 7, '0') FROM generate_series(1, 1000) AS g;

-- one row = one rental (unit + week)
CREATE TEMP TABLE gen AS
SELECT (SELECT max(order_id) FROM rental_order) + row_number() OVER () AS order_id,
       mu.unit_id,
       mu.model_id,
       (SELECT min(customer_id) FROM customer WHERE name LIKE 'Client %') + floor(random() * 1000)::int AS customer_id,
       timestamptz '2025-10-06 09:00' + w * interval '7 days' AS start_time,
       1 + floor(random() * 4)::int AS days,
       random() AS r
FROM generate_series(0, 63) AS w
CROSS JOIN model_unit mu
WHERE mu.serial_number LIKE 'GEN-%'
  AND random() < 0.5;

ALTER TABLE gen ADD COLUMN end_time timestamptz, ADD COLUMN status text;
UPDATE gen SET end_time = start_time + days * interval '1 day';
UPDATE gen SET status = CASE
    WHEN start_time > '2026-12-06 12:00' THEN 'confirmed'
    WHEN end_time   > '2026-12-06 12:00' THEN 'picked_up'
    WHEN r < 0.02                        THEN 'picked_up'
    ELSE 'closed' END;

INSERT INTO rental_order (order_id, customer_id, coordinator_id, status, start_time, end_time)
SELECT order_id, customer_id, 1, status, start_time, end_time FROM gen;

INSERT INTO order_item (order_id, model_id, quantity)
SELECT order_id, model_id, 1 FROM gen;

INSERT INTO allocation (orderitem_id, unit_id, period)
SELECT oi.orderitem_id, g.unit_id, tstzrange(g.start_time, g.end_time + interval '2 hours')
FROM gen g JOIN order_item oi ON oi.order_id = g.order_id;

INSERT INTO handover (allocation_id, staff_id, handed_over_at, initial_condition)
SELECT a.allocation_id, 3, g.start_time - interval '15 minutes', 'ok'
FROM gen g JOIN order_item oi ON oi.order_id = g.order_id JOIN allocation a ON a.orderitem_id = oi.orderitem_id
WHERE g.status IN ('picked_up', 'closed');

INSERT INTO unit_return (allocation_id, staff_id, returned_at)
SELECT a.allocation_id, 3, g.end_time - interval '1 hour'
FROM gen g JOIN order_item oi ON oi.order_id = g.order_id JOIN allocation a ON a.orderitem_id = oi.orderitem_id
WHERE g.status = 'closed';

-- approx 3% damaged
INSERT INTO inspection (allocation_id, technician_id, inspected_at, outcome)
SELECT a.allocation_id, 4, g.end_time + interval '1 hour',
       CASE WHEN random() < 0.03 THEN 'damaged' ELSE 'returned_ok' END
FROM gen g JOIN order_item oi ON oi.order_id = g.order_id JOIN allocation a ON a.orderitem_id = oi.orderitem_id
WHERE g.status = 'closed';

-- R2b: a unit whose latest rental was inspected as damaged becomes damaged;UPDATE model_unit mu SET status = 'damaged'
FROM (SELECT DISTINCT ON (a.unit_id) a.unit_id, i.outcome
      FROM allocation a LEFT JOIN inspection i ON i.allocation_id = a.allocation_id
      WHERE a.status = 'active'
      ORDER BY a.unit_id, lower(a.period) DESC) AS last_rental
WHERE mu.unit_id = last_rental.unit_id
  AND mu.serial_number LIKE 'GEN-%'
  AND last_rental.outcome = 'damaged';

SELECT setval(pg_get_serial_sequence('rental_order', 'order_id'), (SELECT max(order_id) FROM rental_order));
ANALYZE;

SELECT 'allocation' AS tbl, count(*) FROM allocation
UNION ALL SELECT 'rental_order', count(*) FROM rental_order
UNION ALL SELECT 'inspection', count(*) FROM inspection;
SELECT status, count(*) FROM rental_order GROUP BY status ORDER BY count(*) DESC;
