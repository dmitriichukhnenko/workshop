SET NAMES utf8mb4;
USE IST04_Project;

-- До конца показа оставьте это подключение открытым. Изменения видны в нём до ручного отката.
DELIMITER //
BEGIN NOT ATOMIC
    IF @@in_transaction THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'В этом подключении уже открыта транзакция';
    END IF;
    START TRANSACTION;

    -- T1. Вставляем должность с пробелами по краям названия.
    SET @title = '  Старший кассир  ';
    INSERT INTO job_position (name, salary) VALUES (@title, 75000);
    SET @position_id = LAST_INSERT_ID();

    -- T2. Вместо 1 ₽ триггер запишет 2 × 749 ₽ по цене на дату чека.
    SELECT quantity, total_amount INTO @old_qty, @old_line
    FROM receipt_item WHERE receipt_item_id = 2 AND product_id = 1;

    UPDATE receipt_item SET quantity = 2, total_amount = 1
    WHERE receipt_item_id = 2 AND product_id = 1;

    -- T3. Обновляем чеки после изменения строки. Второй чек включает ещё одну позицию на 94 ₽.
    SELECT total_amount INTO @total_1 FROM receipt WHERE receipt_id = 1;
    SELECT total_amount INTO @total_2 FROM receipt WHERE receipt_id = 2;
    UPDATE receipt SET total_amount = 1 WHERE receipt_id IN (1, 2);
END//
DELIMITER ;

SELECT job_position_id AS Код, CONCAT('[', @title, ']') AS Передали,
       CONCAT('[', name, ']') AS Записано, salary AS Оклад
FROM job_position WHERE job_position_id = @position_id;

SELECT receipt_item_id AS Позиция, @old_qty AS `Кол-во до`, quantity AS `Кол-во после`,
       @old_line AS `Сумма до`, 1.00 AS Передали, total_amount AS Записано
FROM receipt_item WHERE receipt_item_id = 2 AND product_id = 1;

SELECT r.receipt_id AS Чек,
       CAST(IF(r.receipt_id = 1, @total_1, @total_2) AS DECIMAL(12,2)) AS `Итог до`,
       1.00 AS Передали, SUM(i.total_amount) AS `Сумма позиций`, r.total_amount AS Записано
FROM receipt r JOIN receipt_item i ON i.receipt_id = r.receipt_id
WHERE r.receipt_id IN (1, 2)
GROUP BY r.receipt_id, r.total_amount ORDER BY r.receipt_id;

-- После проверки выполните отдельно в том же подключении
-- ROLLBACK;
