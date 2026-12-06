CREATE INDEX idx_order_picked_up ON rental_order (end_time) WHERE status = 'picked_up';
ANALYZE rental_order;