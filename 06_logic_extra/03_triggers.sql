SET NAMES utf8mb4;
USE IST04_Project;

DELIMITER //
BEGIN NOT ATOMIC
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- T1. Пробелы по краям названия удаляются. Пустое название и нулевой оклад запрещены.
    INSERT INTO job_position (name, salary) VALUES ('  Старший кассир  ', 75000);
    SELECT name AS Должность, salary AS Оклад FROM job_position
    WHERE job_position_id = LAST_INSERT_ID();

    -- T2. Для чека от 20 августа действует цена 749 ₽. Количество 0 вызывает отказ.
    UPDATE receipt_item SET quantity = 2, total_amount = 1
    WHERE receipt_item_id = 2 AND product_id = 1;
    SELECT quantity AS Количество, total_amount AS Стоимость
    FROM receipt_item WHERE receipt_item_id = 2 AND product_id = 1;

    -- T3. Ручной итог 1 ₽ заменяется суммой строк. Ожидаются 799 ₽ и 1 592 ₽.
    UPDATE receipt SET total_amount = 1 WHERE receipt_id IN (1, 2);
    SELECT receipt_id AS Чек, total_amount AS Итог
    FROM receipt WHERE receipt_id IN (1, 2) ORDER BY receipt_id;

    ROLLBACK;
END//
DELIMITER ;
