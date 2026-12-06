-- 2_process.sql
-- 1 successful scenario (order 4) + 2 alternative cases (orders 5, 6)
-- schema.sql -> 3_rules.sql -> 2_data_demo.sql -> 2_process.sql

SET TIME ZONE 'Europe/Kyiv';

-- order 4, BrightStage Events, 2 Aurora, 25.11–27.11
-- request
INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time)
VALUES (1, 2, 'requested', '2026-11-25 09:00', '2026-11-27 18:00');
INSERT INTO order_item (order_id, model_id, quantity) VALUES (4, 1, 2);
-- check free Aurora units for this time 
SELECT mu.serial_number FROM model_unit mu
WHERE mu.model_id = 1 AND mu.status = 'available'
  AND NOT EXISTS (SELECT 1 FROM allocation a WHERE a.unit_id = mu.unit_id AND a.status = 'active'
                  AND a.period && '[2026-11-25 09:00, 2026-11-27 20:00)'::tstzrange);
-- (from R2: lock units, book only 'available' ones)
BEGIN;
UPDATE rental_order SET status = 'confirmed' WHERE order_id = 4;
SELECT unit_id, status FROM model_unit WHERE unit_id IN (1, 2) FOR UPDATE;
INSERT INTO allocation (orderitem_id, unit_id, period)
SELECT 6, unit_id, '[2026-11-25 09:00, 2026-11-27 20:00)' FROM model_unit   -- allocation 8: AUR-001, 9: AUR-002
WHERE unit_id IN (1, 2) AND status = 'available' ORDER BY unit_id;
COMMIT;
-- hand over
INSERT INTO handover VALUES (8, 3, '2026-11-25 08:45', 'ok'), (9, 3, '2026-11-25 08:45', 'ok');
UPDATE rental_order SET status = 'picked_up' WHERE order_id = 4;
-- return
INSERT INTO unit_return VALUES (8, 3, '2026-11-27 17:30'), (9, 3, '2026-11-27 17:30');
UPDATE rental_order SET status = 'returned' WHERE order_id = 4;
-- inspect
INSERT INTO inspection VALUES (8, 4, '2026-11-27 19:00', 'returned_ok'), (9, 4, '2026-11-27 19:00', 'returned_ok');
-- close only if every handed-over unit was inspected 
UPDATE rental_order SET status = 'closed'
WHERE order_id = 4
  AND NOT EXISTS (SELECT 1 FROM handover h
                  JOIN allocation a USING (allocation_id)
                  JOIN order_item oi USING (orderitem_id)
                  LEFT JOIN inspection i USING (allocation_id)
                  WHERE oi.order_id = 4 AND i.allocation_id IS NULL);

-- Case A: partial + late return. Order 5, Kyiv Expo, 2 Nova, 28.11–30.11 
INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time)
VALUES (2, 1, 'picked_up', '2026-11-28 10:00', '2026-11-30 10:00');
INSERT INTO order_item (order_id, model_id, quantity) VALUES (5, 2, 2);
INSERT INTO allocation (orderitem_id, unit_id, period) VALUES
    (7, 4, '[2026-11-28 10:00, 2026-11-30 12:00)'),   -- allocation 10: NOV-001
    (7, 6, '[2026-11-28 10:00, 2026-11-30 12:00)');   -- allocation 11: NOV-003
INSERT INTO handover VALUES (10, 3, '2026-11-28 09:40', 'ok'), (11, 3, '2026-11-28 09:40', 'ok');
-- NOV-001 returned one day late; NOV-003 never returned
INSERT INTO unit_return VALUES (10, 3, '2026-12-01 11:00');
INSERT INTO inspection VALUES (10, 4, '2026-12-01 13:00', 'returned_ok');
-- try to close -> no change 
UPDATE rental_order SET status = 'closed'
WHERE order_id = 5
  AND NOT EXISTS (SELECT 1 FROM handover h
                  JOIN allocation a USING (allocation_id)
                  JOIN order_item oi USING (orderitem_id)
                  LEFT JOIN inspection i USING (allocation_id)
                  WHERE oi.order_id = 5 AND i.allocation_id IS NULL);

-- Case B: damaged after inspection. Order 6, Lumen Media, AUR-003, 01.12–03.12
INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time)
VALUES (3, 2, 'returned', '2026-12-01 09:00', '2026-12-03 18:00');
INSERT INTO order_item (order_id, model_id, quantity) VALUES (6, 1, 1);
INSERT INTO allocation (orderitem_id, unit_id, period)
VALUES (8, 3, '[2026-12-01 09:00, 2026-12-03 20:00)');   -- allocation 12: AUR-003
INSERT INTO handover VALUES (12, 3, '2026-12-01 08:45', 'ok');
INSERT INTO unit_return VALUES (12, 3, '2026-12-03 17:00');
-- R2b: inspection shows damaged -> unit becomes damaged (cannot be booked) 
WITH new_inspection AS (
    INSERT INTO inspection VALUES (12, 4, '2026-12-03 19:00', 'damaged') RETURNING allocation_id, outcome)
UPDATE model_unit mu SET status = ni.outcome
FROM new_inspection ni JOIN allocation a USING (allocation_id)
WHERE mu.unit_id = a.unit_id AND ni.outcome IN ('damaged', 'lost');
-- close (R3): every handed-over unit is inspected -> UPDATE 1
UPDATE rental_order SET status = 'closed'
WHERE order_id = 6
  AND NOT EXISTS (SELECT 1 FROM handover h JOIN allocation a USING (allocation_id)
                  JOIN order_item oi USING (orderitem_id) LEFT JOIN inspection i USING (allocation_id)
                  WHERE oi.order_id = 6 AND i.allocation_id IS NULL);

--  Result: one row = one booked unit in orders 4–6 
SELECT oi.order_id, o.status, mu.serial_number, o.end_time, r.returned_at, i.outcome, mu.status AS unit_status
FROM rental_order o
JOIN order_item oi USING (order_id)
JOIN allocation a USING (orderitem_id)
JOIN model_unit mu USING (unit_id)
LEFT JOIN unit_return r USING (allocation_id)
LEFT JOIN inspection i USING (allocation_id)
WHERE o.order_id >= 4
ORDER BY a.allocation_id;
