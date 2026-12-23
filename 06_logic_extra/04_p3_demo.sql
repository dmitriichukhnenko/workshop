-- P3 · Чек № 2032 · Учебная база IST04_Project (MariaDB 10.5)
-- В HeidiSQL откройте отдельное подключение с автокоммитом. Выделяйте ОДИН шаг целиком,
-- включая обе строки DELIMITER, и выполняйте выделение. Между шагами не переподключайтесь.
-- Шаг 2 меняет оплату, шаг 4 проводит чек. При любом перерыве после шага 2
-- запустите 05_p3_restore.sql. Обычный ROLLBACK после CALL не отменяет проведение.
-- На чистом наполнении 05_data.sql этого чека нет. Создавать его вручную не нужно.

-- Шаг 1. Исходные данные. Ожидаем один чек, 2 × 351 = 702 ₽, оплата 702 ₽, дата проведения NULL.
SET NAMES utf8mb4;
USE IST04_Project;
SET @demo2032_step = NULL;

-- P3 отбирает все чеки магазина за период. Перед каждым действием заново
-- проверяем всю выбранную секунду и условия, при которых P3 поправит только оплату.
PREPARE check_2032 FROM '
    SELECT COUNT(*) = 1, MAX(c.amount), MAX(c.basis), MAX(r.posted_at)
      INTO @demo2032_ok, @demo2032_paid, @demo2032_basis, @demo2032_posted
    FROM receipt r
    JOIN cash_operation c ON c.cash_operation_id = r.cash_operation_id
    JOIN receipt_item i ON i.receipt_id = r.receipt_id
    JOIN stock_operation s ON s.stock_operation_id = i.stock_operation_id
    JOIN employee e ON e.employee_id = r.employee_id
    WHERE r.receipt_id = 2032 AND r.shop_id = 2 AND r.created_at = ''2026-11-27 15:00:00''
      AND r.total_amount = 702 AND c.cash_operation_id = 2090 AND c.operation_type = 1
      AND c.operation_date = r.created_at AND i.receipt_item_id = 7003
      AND i.product_id = 101 AND i.quantity = 2 AND i.total_amount = 702
      AND s.stock_operation_id = r.stock_operation_id AND s.operation_type = 0
      AND s.shop_id = 2 AND s.product_id = 101 AND s.quantity = 2 AND s.operation_date = r.created_at
      AND e.employment_date <= DATE(r.created_at)
      AND (e.dismissal_date IS NULL OR e.dismissal_date >= DATE(r.created_at))
      AND (SELECT COUNT(*) FROM receipt WHERE shop_id = 2 AND created_at = r.created_at) = 1
      AND (SELECT COUNT(*) FROM receipt WHERE cash_operation_id = 2090) = 1
      AND (SELECT COUNT(*) FROM receipt_item WHERE receipt_id = 2032) = 1
      AND NOT EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = 2032)
      AND (SELECT price FROM product_price WHERE product_id = 101 AND price_date <= r.created_at
           ORDER BY price_date DESC LIMIT 1) = 351
      AND (SELECT COALESCE(SUM(IF(operation_type = 0, -amount, amount)), 0)
           FROM bonus_operation WHERE client_id = r.client_id AND operation_date <= r.created_at) >= 0';
DELIMITER //
BEGIN NOT ATOMIC
    IF @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Откройте свободное подключение с автокоммитом';
    END IF;
    EXECUTE check_2032;
    IF NOT @demo2032_ok OR @demo2032_paid <> 702 OR @demo2032_posted IS NOT NULL
       OR BINARY @demo2032_basis <> BINARY 'Оплата покупки' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек 2032 отсутствует, уже проведён или изменился. Проверьте данные';
    END IF;
    SET @demo2032_step = 1;
    SELECT r.receipt_id AS Чек, r.created_at AS Время, r.shop_id AS Магазин, p.name AS Товар,
           i.quantity AS Количество, r.total_amount AS Итог, c.amount AS Оплата, r.posted_at AS Проведён
    FROM receipt r JOIN receipt_item i USING(receipt_id)
    JOIN product p USING(product_id) JOIN cash_operation c USING(cash_operation_id)
    WHERE r.receipt_id = 2032;
END//
DELIMITER ;

-- Шаг 2. Задаём расхождение в 2 ₽. Пометка позволит восстановить только нашу пробную оплату.
USE IST04_Project;
DELIMITER //
BEGIN NOT ATOMIC
    IF NOT (@demo2032_step <=> 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Выполните шаг 1 в этом же подключении';
    END IF;
    EXECUTE check_2032;
    IF NOT @demo2032_ok OR @demo2032_posted IS NOT NULL
       OR @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сначала проверьте исходные данные на шаге 1';
    END IF;
    UPDATE cash_operation c JOIN receipt r ON r.cash_operation_id = c.cash_operation_id
    SET c.amount = 700, c.basis = 'Оплата покупки [демо P3 №2032]'
    WHERE c.cash_operation_id = 2090 AND c.amount = 702 AND BINARY c.basis = BINARY 'Оплата покупки'
      AND r.receipt_id = 2032 AND r.posted_at IS NULL AND r.total_amount = 702;
    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Оплата изменилась. Показ остановлен';
    END IF;
    SET @demo2032_step = 2;
    SELECT r.receipt_id AS Чек, r.total_amount AS Итог, c.amount AS Оплата,
           r.total_amount - c.amount AS Расхождение, r.posted_at AS Проведён
    FROM receipt r JOIN cash_operation c USING(cash_operation_id) WHERE r.receipt_id = 2032;
END//
DELIMITER ;

-- Шаг 3. Расчёт (RASCET). Во вкладке событий CALCULATED. Отклонение 2 ₽, оплата остаётся 700 ₽, проведение NULL.
USE IST04_Project;
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE t DATETIME DEFAULT '2026-11-27 15:00:00';
    IF NOT (@demo2032_step <=> 2) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Выполните шаг 2 в этом же подключении';
    END IF;
    EXECUTE check_2032;
    IF NOT @demo2032_ok OR @@in_transaction OR NOT @@autocommit
       OR BINARY @demo2032_basis <> BINARY 'Оплата покупки [демо P3 №2032]'
       OR @demo2032_paid <> 700 OR @demo2032_posted IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте шаг 2 и состояние чека 2032';
    END IF;
    SET @ist04_output = 'DETAIL';
    CALL IST04_Project.sp_close_period(t, t, 2, NULL, NULL, 'RASCET',
        @n, @l, @s, @d, @e, @w);
    SET @ist04_output = NULL;
    SELECT @n AS Чеков, @l AS Строк, @s AS Продажи, @d AS Отклонения,
           @e AS Ошибки, @w AS Предупреждения, c.amount AS Оплата, r.posted_at AS Проведён
    FROM receipt r JOIN cash_operation c USING(cash_operation_id) WHERE r.receipt_id = 2032;
    EXECUTE check_2032;
    IF NOT (@n <=> 1) OR NOT (@l <=> 1) OR NOT (@s <=> 702) OR NOT (@d <=> 2)
       OR NOT (@e <=> 0) OR NOT (@w <=> 0) OR NOT @demo2032_ok OR @demo2032_paid <> 700
       OR @demo2032_posted IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте результат P3. Сначала выполните 05_p3_restore.sql';
    END IF;
    SET @demo2032_step = 3;
END//
DELIMITER ;

-- Шаг 4. Проведение (PROVEDENIE). POSTED. Исправлено 2 ₽, оплата становится 702 ₽, дата проведения заполнена.
USE IST04_Project;
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE t DATETIME DEFAULT '2026-11-27 15:00:00';
    IF NOT (@demo2032_step <=> 3) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Выполните шаг 3 в этом же подключении';
    END IF;
    EXECUTE check_2032;
    IF NOT @demo2032_ok OR @@in_transaction OR NOT @@autocommit
       OR BINARY @demo2032_basis <> BINARY 'Оплата покупки [демо P3 №2032]'
       OR @demo2032_paid <> 700 OR @demo2032_posted IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте шаг 3 и состояние чека 2032';
    END IF;
    SET @ist04_output = 'DETAIL';
    CALL IST04_Project.sp_close_period(t, t, 2, NULL, NULL, 'PROVEDENIE',
        @n, @l, @s, @d, @e, @w);
    SET @ist04_output = NULL;
    SELECT @n AS Чеков, @l AS Строк, @s AS Продажи, @d AS Отклонения,
           @e AS Ошибки, @w AS Предупреждения, c.amount AS Оплата, r.posted_at AS Проведён
    FROM receipt r JOIN cash_operation c USING(cash_operation_id) WHERE r.receipt_id = 2032;
    EXECUTE check_2032;
    IF NOT (@n <=> 1) OR NOT (@l <=> 1) OR NOT (@s <=> 702) OR NOT (@d <=> 2)
       OR NOT (@e <=> 0) OR NOT (@w <=> 0) OR NOT @demo2032_ok OR @demo2032_paid <> 702
       OR @demo2032_posted IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте результат P3. Сначала выполните 05_p3_restore.sql';
    END IF;
    SET @demo2032_step = 4, @demo2032_stamp = @demo2032_posted;
END//
DELIMITER ;

-- Шаг 5. Повтор (ALREADY_POSTED). Принято 0 чеков, 1 предупреждение. Дата проведения прежняя.
USE IST04_Project;
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE t DATETIME DEFAULT '2026-11-27 15:00:00';
    IF NOT (@demo2032_step <=> 4) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Выполните шаг 4 в этом же подключении';
    END IF;
    EXECUTE check_2032;
    IF NOT @demo2032_ok OR @@in_transaction OR NOT @@autocommit
       OR BINARY @demo2032_basis <> BINARY 'Оплата покупки [демо P3 №2032]'
       OR @demo2032_paid <> 702 OR NOT (@demo2032_posted <=> @demo2032_stamp) OR @demo2032_posted IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте шаг 4 и состояние чека 2032';
    END IF;
    SET @ist04_output = 'DETAIL';
    CALL IST04_Project.sp_close_period(t, t, 2, NULL, NULL, 'PROVEDENIE',
        @n, @l, @s, @d, @e, @w);
    SET @ist04_output = NULL;
    SELECT @n AS Чеков, @l AS Строк, @s AS Продажи, @d AS Отклонения,
           @e AS Ошибки, @w AS Предупреждения, c.amount AS Оплата, r.posted_at AS Проведён
    FROM receipt r JOIN cash_operation c USING(cash_operation_id) WHERE r.receipt_id = 2032;
    EXECUTE check_2032;
    IF NOT (@n <=> 0) OR NOT (@l <=> 0) OR NOT (@s <=> 0) OR NOT (@d <=> 0)
       OR NOT (@e <=> 0) OR NOT (@w <=> 1) OR NOT @demo2032_ok OR @demo2032_paid <> 702
       OR NOT (@demo2032_posted <=> @demo2032_stamp) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте результат P3. Сначала выполните 05_p3_restore.sql';
    END IF;
    SET @demo2032_step = 5;
    DEALLOCATE PREPARE check_2032;
END//
DELIMITER ;

-- После показа выполните 05_p3_restore.sql целиком. При необходимости повторите с шага 1.
