-- Восстановление чека № 2032 после любого шага 04_p3_demo.sql.
-- Выделите файл целиком. Можно запустить и в новом подключении с автокоммитом.
-- Меняем только помеченную оплату и связанный с ней чек. Чужое проведение не отменяем.
SET NAMES utf8mb4;
USE IST04_Project;
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE t DATETIME DEFAULT '2026-11-27 15:00:00';
    DECLARE changed_rows INT;
    IF @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Откройте свободное подключение с автокоммитом';
    END IF;

    -- Обе записи возвращаем одним атомарным UPDATE. При обновлении чека T3 суммирует позиции.
    UPDATE cash_operation c JOIN receipt r ON r.cash_operation_id = c.cash_operation_id
    SET c.amount = 702, c.basis = 'Оплата покупки', r.posted_at = NULL
    WHERE r.receipt_id = 2032 AND r.shop_id = 2 AND r.created_at = t AND r.total_amount = 702
      AND c.cash_operation_id = 2090 AND c.operation_type = 1 AND c.operation_date = t
      AND BINARY c.basis = BINARY 'Оплата покупки [демо P3 №2032]'
      AND ((c.amount = 700 AND r.posted_at IS NULL) OR (c.amount = 702 AND r.posted_at IS NOT NULL))
      AND (SELECT COUNT(*) FROM receipt WHERE cash_operation_id = 2090) = 1
      AND NOT EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = 2032)
      AND (SELECT COUNT(*) FROM receipt_item WHERE receipt_id = 2032) = 1
      AND EXISTS (SELECT 1 FROM receipt_item i WHERE i.receipt_id = 2032 AND i.receipt_item_id = 7003
                  AND i.product_id = 101 AND i.quantity = 2 AND i.total_amount = 702);
    SET changed_rows = ROW_COUNT();

    IF NOT EXISTS (
        SELECT 1 FROM receipt r JOIN cash_operation c USING(cash_operation_id)
        WHERE r.receipt_id = 2032 AND r.shop_id = 2 AND r.created_at = t AND r.posted_at IS NULL
          AND r.total_amount = 702 AND c.cash_operation_id = 2090 AND c.amount = 702
          AND BINARY c.basis = BINARY 'Оплата покупки'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Восстановление отклонено. Проверьте чек 2032 и оплату 2090';
    END IF;
    SET @demo2032_step = NULL, @demo2032_stamp = NULL;
    SELECT IF(changed_rows > 0, 'Восстановлено', 'Уже в исходном состоянии') AS Результат,
           r.receipt_id AS Чек, r.total_amount AS Итог, c.amount AS Оплата,
           c.basis AS Основание, r.posted_at AS Проведён
    FROM receipt r JOIN cash_operation c USING(cash_operation_id) WHERE r.receipt_id = 2032;
END//
DELIMITER ;
