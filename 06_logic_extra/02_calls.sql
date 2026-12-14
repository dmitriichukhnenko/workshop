SET NAMES utf8mb4;
USE IST04_Project;

-- P1. На 1 ноября работают 50 продавцов-кассиров, фонд оплаты равен 3 250 000 ₽.
CALL IST04_Project.sp_get_staff_roster('2026-11-01', 1, 1, @count, @fund);
SELECT @count AS Численность, @fund AS `Фонд оплаты труда`;

-- P2. Два штопора по 351 ₽. Остаток магазина после продажи — 2 шт., начисление — 21,06.
SET @id = NULL, @cash = NULL, @stock = NULL;
CALL IST04_Project.sp_create_sale(2, 2, 101, 2, 2, 2, '2026-11-27 15:00:00', 3,
    @id, @amount, @qty_left, @bonus);
SELECT @id AS Чек, @amount AS Сумма, @qty_left AS Остаток, @bonus AS Бонусы;

SELECT r.receipt_id AS Чек, i.total_amount AS Строка, r.total_amount AS Итог,
       c.amount AS Оплата, s.quantity AS Расход, COALESCE(b.amount, 0) AS Начислено
FROM IST04_Project.receipt r
JOIN IST04_Project.receipt_item i ON i.receipt_id = r.receipt_id
JOIN IST04_Project.cash_operation c ON c.cash_operation_id = r.cash_operation_id
JOIN IST04_Project.stock_operation s ON s.stock_operation_id = i.stock_operation_id
LEFT JOIN IST04_Project.bonus_operation b ON b.receipt_id = r.receipt_id AND b.operation_type = 1
WHERE r.receipt_id = @id;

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

-- P3. Расчёт за 2 октября по магазину № 1. Один чек на 799 ₽, отклонений нет.
CALL IST04_Project.sp_close_period('2026-10-02 00:00:00', '2026-10-02 23:59:59', 1, NULL, NULL, 'RASCET',
    @checks, @items, @sales, @diff, @errors, @warnings);
SELECT @checks AS Чеков, @items AS Строк, @sales AS Продажи, @diff AS Отклонения,
       @errors AS Ошибки, @warnings AS Предупреждения;
