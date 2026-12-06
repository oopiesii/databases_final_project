# Інструкція із запуску

Версія: PostgreSQL 16.15 (клієнт psql 16.15). Перевірено на чистій базі на Windows, PowerShell.
Якщо сервер слухає не порт 5432, до кожної команди `psql` і `createdb` додати `-p <порт>`.

## 1. Створити базу

    createdb -U postgres rental_perf

## 2. Запустити файли по черзі

    psql -U postgres -d rental_perf -f schema.sql
    psql -U postgres -d rental_perf -f 3_rules.sql
    psql -U postgres -d rental_perf -f 2_data_demo.sql
    psql -U postgres -d rental_perf -f 2_process.sql
    psql -U postgres -d rental_perf -f 2_data_big.sql

`2_data_big.sql` генерує близько 32 000 замовлень і триває довше за інші. Його не можна запускати повторно на тій самій базі. Щоб почати спочатку, потрібно видалити і створити базу:

    dropdb -U postgres rental_perf
    createdb -U postgres rental_perf

## 3. Виміри продуктивності (роль 4)

    psql -U postgres -d rental_perf -f 4_explain_before.sql -o 4_before_output.txt
    psql -U postgres -d rental_perf -f 4_indexes.sql
    psql -U postgres -d rental_perf -f 4_explain_after.sql -o 4_after_output.txt

Порівняння Q2 з індексом і без: `4_q2_repeat.sql` (запускається двічі, один раз після `DROP INDEX idx_order_picked_up;`).

## Інші файли

`3_checks.sql`, `3_transaction.sql`, `3_concurrency.sql` запускаються окремо на чистій базі після `schema.sql` і `3_rules.sql`. До великого набору даних їх додавати не треба.