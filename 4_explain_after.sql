SET TIME ZONE 'Europe/Kyiv';

SELECT 'indexes' AS step;
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE tablename IN ('allocation', 'rental_order');

SELECT 'Q1 after' AS step;
EXPLAIN (ANALYZE, BUFFERS)
SELECT m.name AS model,
       count(*) AS free,
       string_agg(mu.serial_number, ', ') AS free_units
FROM model m
JOIN model_unit mu ON mu.model_id = m.model_id
WHERE mu.status = 'available'
  AND NOT EXISTS (SELECT 1 FROM allocation a
                  WHERE a.unit_id = mu.unit_id AND a.status = 'active'
                    AND a.period && '[2026-12-12 08:00, 2026-12-13 10:00)'::tstzrange)
GROUP BY m.name
ORDER BY m.name;

SELECT 'Q2 after' AS step;
EXPLAIN (ANALYZE, BUFFERS)
SELECT o.order_id, c.name AS customer, c.contact_phone,
       timestamptz '2026-12-06 12:00' - o.end_time AS overdue,
       count(*) AS handed_over,
       count(*) FILTER (WHERE r.allocation_id IS NULL) AS not_returned
FROM rental_order o
JOIN customer c ON c.customer_id = o.customer_id
JOIN order_item oi ON oi.order_id = o.order_id
JOIN allocation a ON a.orderitem_id = oi.orderitem_id
JOIN handover h ON h.allocation_id = a.allocation_id
LEFT JOIN unit_return r ON r.allocation_id = a.allocation_id
WHERE o.status = 'picked_up'
  AND o.end_time < timestamptz '2026-12-06 12:00'
GROUP BY o.order_id, c.name, c.contact_phone, o.end_time
ORDER BY overdue DESC;

SELECT 'insert after' AS step;
BEGIN;
EXPLAIN (ANALYZE)
INSERT INTO rental_order (customer_id, coordinator_id, status, start_time, end_time)
SELECT 1, 1, 'picked_up', '2026-01-01 09:00', '2026-01-02 09:00'
FROM generate_series(1, 20000);
ROLLBACK;

SELECT 'sizes' AS step;
SELECT relname, pg_size_pretty(pg_total_relation_size(oid)) AS size
FROM pg_class
WHERE relname IN ('allocation', 'rental_order', 'idx_order_picked_up');
