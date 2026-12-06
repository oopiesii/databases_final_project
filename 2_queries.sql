-- 2_queries.sql
-- After 2_process.sql or 2_data_big.sql
-- today = 2026-12-06 12:00; a unit is busy only while allocation.status = 'active'

SET TIME ZONE 'Europe/Kyiv';

-- Q1. Free units per model for 12.12 08:00 – 13.12 08:00 (+2 h buffer)
-- One row = one model: how many units are free and which ones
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

-- Q2. Overdue returns
-- One row = one overdue order: how many units were handed over and how many are still not returned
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

-- Q3. Utilization by model and month (a rental counts in the month it started)
-- One row = (month, model): number of rented units and total rented unit days
SELECT to_char(o.start_time, 'YYYY-MM') AS month,
       m.name AS model,
       count(*) AS rentals,
       round(sum(extract(epoch FROM o.end_time - o.start_time)) / 86400, 1) AS rented_unit_days
FROM allocation a
JOIN model_unit mu ON mu.unit_id = a.unit_id
JOIN model m ON m.model_id = mu.model_id
JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
JOIN rental_order o ON o.order_id = oi.order_id
WHERE a.status = 'active'
GROUP BY month, m.name
ORDER BY month, rented_unit_days DESC;

-- Q4. Customers with damaged or lost units
-- One row = one customer: inspected units, problem units and their share in %
SELECT c.name AS customer,
       count(*) AS inspected_units,
       count(*) FILTER (WHERE i.outcome IN ('damaged', 'lost')) AS problem_units,
       round(100.0 * count(*) FILTER (WHERE i.outcome IN ('damaged', 'lost')) / count(*), 1) AS problem_pct
FROM customer c
JOIN rental_order o ON o.customer_id = c.customer_id
JOIN order_item oi ON oi.order_id = o.order_id
JOIN allocation a ON a.orderitem_id = oi.orderitem_id
JOIN inspection i ON i.allocation_id = a.allocation_id
GROUP BY c.name
HAVING count(*) FILTER (WHERE i.outcome IN ('damaged', 'lost')) > 0
ORDER BY problem_units DESC, problem_pct DESC;
