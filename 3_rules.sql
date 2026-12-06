-- 3_rules.sql
-- Бізнес-правила
-- Запускати після schema.sql
-- Операції R2, R2b, R3 показані на даних у 3_checks.sql.


-- R1: одну одиницю не можна забронювати на час, що перетинається
-- На P4 ми бачили, що FK і CHECK на рядку не ловлять перетин інтервалів.
-- Інтервали напіввідкриті [start, end), як на P11: бронь до 12:00 і бронь з 12:00 не конфліктують
-- period уже включає 2 години на перевірку після оренди
-- Скасовані й замінені броні не враховуються (status = 'active')

CREATE EXTENSION IF NOT EXISTS btree_gist;

ALTER TABLE allocation
    ADD CONSTRAINT allocation_no_overlap
    EXCLUDE USING gist (unit_id WITH =, period WITH &&)
    WHERE (status = 'active');


-- R2: не можна бронювати пошкоджену або загублену одиницю.
-- Кожне бронювання робимо так:
--
--   BEGIN;
--   SELECT unit_id, status FROM model_unit WHERE unit_id = <одиниця> FOR UPDATE;
--   INSERT INTO allocation (orderitem_id, unit_id, period)
--   SELECT <позиція>, unit_id, <період>
--   FROM model_unit
--   WHERE unit_id = <одиниця> AND status = 'available'
--   RETURNING allocation_id;
--   COMMIT;
--
-- Якщо одиниця damaged/lost, вставиться 0 рядків (INSERT 0 0).
-- FOR UPDATE блокує рядок одиниці: поки йде бронювання, технік не може паралельно змінити її статус, і навпаки


-- R2b: якщо інспекція показала damaged або lost, одиниця отримує цей статус.
-- Інспекцію і зміну статусу робимо одним запитом, тому вони проходять разом:
--
--   WITH new_inspection AS (
--       INSERT INTO inspection (allocation_id, technician_id, inspected_at, outcome)
--       VALUES (<бронь>, <технік>, <час>, <результат>)
--       RETURNING allocation_id, outcome
--   )
--   UPDATE model_unit mu
--   SET status = ni.outcome
--   FROM new_inspection ni
--   JOIN allocation a ON a.allocation_id = ni.allocation_id
--   WHERE mu.unit_id = a.unit_id
--     AND ni.outcome IN ('damaged', 'lost')
--   RETURNING mu.unit_id, mu.status;


-- R3: замовлення можна закрити, тільки якщо всі видані одиниці проінспектовані.
-- Закриття робимо так:
--
--   UPDATE rental_order o
--   SET status = 'closed'
--   WHERE o.order_id = <замовлення>
--     AND NOT EXISTS (
--         SELECT 1
--         FROM handover h
--         JOIN allocation a ON a.allocation_id = h.allocation_id
--         JOIN order_item oi ON oi.orderitem_id = a.orderitem_id
--         WHERE oi.order_id = o.order_id
--           AND NOT EXISTS (SELECT 1 FROM inspection i WHERE i.allocation_id = h.allocation_id)
--     )
--   RETURNING order_id, status;
--
-- Якщо є хоч одна видана одиниця без інспекції, оновиться 0 рядків (UPDATE 0)