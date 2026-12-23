SET NAMES utf8mb4;
USE IST04_Project;

-- P1. На 1 ноября работают 50 продавцов-кассиров, фонд оплаты равен 3 250 000 ₽.
CALL IST04_Project.sp_get_staff_roster('2026-11-01', 1, 1, @count, @fund);

-- P2. Два штопора по 351 ₽. Секунду чека № 2032 оставляем для P3.
SET @id = NULL, @cash = NULL, @stock = NULL;
CALL IST04_Project.sp_create_sale(2, 2, 101, 2, 2, 2, '2026-11-27 15:00:10', 3,
    @id, @amount, @qty_left, @bonus);

-- Продажа уже зафиксирована. Удаляем только документы пробной покупки.
SELECT cash_operation_id, stock_operation_id INTO @cash, @stock FROM IST04_Project.receipt WHERE receipt_id = @id;
START TRANSACTION;
DELETE FROM IST04_Project.bonus_operation WHERE receipt_id = @id;
DELETE FROM IST04_Project.receipt_item WHERE receipt_id = @id;
DELETE FROM IST04_Project.receipt WHERE receipt_id = @id;
DELETE FROM IST04_Project.stock_operation WHERE stock_operation_id = @stock;
DELETE FROM IST04_Project.cash_operation WHERE cash_operation_id = @cash;
COMMIT;
SET @id = NULL, @cash = NULL, @stock = NULL;

-- P3. Чек № 2032 показан отдельно в 04_p3_demo.sql. После показа выполните 05_p3_restore.sql.
