SET TIME ZONE 'Europe/Kyiv';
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

