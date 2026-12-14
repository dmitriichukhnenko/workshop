-- Ровно 18 обязательных сценариев: Q1–Q3, P1–P3, T1–T3, по одному «+» и «−».
-- Запускайте одним подключением после 04_schema.sql -> 06_logic.sql -> 05_data.sql.
-- Для SELECT отрицательный сценарий — пустая выдача. Для записи проверяем текст SIGNAL.
-- Прогоны проводят операции в отдельном временном магазине, затем удаляют учебные записи.
-- Не запускать одновременно с другими прогонами на этой же базе.

/*
-- Ручные примеры на учебной копии после загрузки 05_data.sql.
USE wine_retail;

-- P1: дата, код должности (1 — кассир), только работающие (1 — да, 0 — все),
-- выходные переменные для числа сотрудников и фонда оплаты труда.
CALL sp_get_staff_roster('2026-11-01', 1, 1, @demo_staff, @demo_payroll);
SELECT @demo_staff AS `Сотрудников`, @demo_payroll AS `Фонд, руб.`;

-- P2: код магазина, код сотрудника, корзина, код клиента (NULL — без клиента),
-- момент продажи, ставка бонусов в процентах, затем четыре выходные переменные.
-- В корзине укажите коды товара и склада, количество и, если нужна, скидку в процентах.
-- Цена берётся из истории цен на момент продажи.
SET @demo_sold_at = NOW();
CALL sp_create_sale(1, 1,
    JSON_ARRAY(JSON_OBJECT('product_id', 1, 'warehouse_type_id', 1, 'quantity', 1)),
    1, @demo_sold_at, 3, @demo_receipt, @demo_amount, @demo_stock, @demo_bonus);
SELECT @demo_receipt AS `Код чека`, @demo_amount AS `Сумма, руб.`,
       @demo_stock AS `Остаток`, @demo_bonus AS `Бонусы`;

-- P3: начало и конец периода, коды магазина, региона, поставщика, режим,
-- затем шесть выходных переменных. NULL снимает фильтр по региону или поставщику.
-- Выполните после P2 в том же подключении. PREVIEW записывает сверку, оставляя чек открытым.
CALL sp_close_period(@demo_sold_at, @demo_sold_at, 1, NULL, NULL, 'PREVIEW',
    @demo_receipts, @demo_lines, @demo_sales, @demo_diff, @demo_errors, @demo_warnings);
*/

SET NAMES utf8mb4;
USE wine_retail;

DROP PROCEDURE IF EXISTS sp_test_finish;
DROP PROCEDURE IF EXISTS sp_test_run;
DROP PROCEDURE IF EXISTS sp_test_cleanup;
DROP PROCEDURE IF EXISTS sp_test_assert;
DROP TEMPORARY TABLE IF EXISTS workshop_results;
CREATE TEMPORARY TABLE workshop_results (
    seq INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    test_id VARCHAR(12) NOT NULL UNIQUE,
    result VARCHAR(4) NOT NULL,
    observation VARCHAR(255) NOT NULL
) ENGINE=MEMORY;

DELIMITER //

CREATE PROCEDURE sp_test_assert(IN test_code VARCHAR(12), IN ok BOOLEAN, IN detail VARCHAR(255))
BEGIN
    INSERT INTO workshop_results (test_id, result, observation)
    VALUES (test_code, IF(ok, 'PASS', 'FAIL'), detail);
END//

-- Очистка ограничена созданными этой сессией магазином и карточкой товара.
CREATE PROCEDURE sp_test_cleanup(IN fixture_shop INT, IN fixture_product INT)
BEGIN
    DECLARE saved_safe_updates BOOLEAN DEFAULT @@SESSION.sql_safe_updates;
    DECLARE payment_ids_created BOOLEAN DEFAULT FALSE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        IF payment_ids_created THEN
            DROP TEMPORARY TABLE IF EXISTS workshop_payment_ids;
        END IF;
        SET SESSION sql_safe_updates = saved_safe_updates;
        RESIGNAL;
    END;

    SET SESSION sql_safe_updates = 0;
    START TRANSACTION;
    DELETE l FROM audit_log l LEFT JOIN period_close p ON p.run_id = l.run_id
        LEFT JOIN receipt r ON r.receipt_id = l.receipt_id
        WHERE p.shop_id = fixture_shop OR r.shop_id = fixture_shop;
    DELETE b FROM bonus_operation b JOIN receipt r ON r.receipt_id = b.receipt_id WHERE r.shop_id = fixture_shop;
    CREATE TEMPORARY TABLE workshop_payment_ids AS
        SELECT cash_operation_id FROM receipt WHERE shop_id = fixture_shop;
    SET payment_ids_created = TRUE;
    DELETE c FROM cash_operation c JOIN receipt r ON r.receipt_id = c.refund_receipt_id WHERE r.shop_id = fixture_shop;
    DELETE FROM stock_operation WHERE shop_id = fixture_shop;
    DELETE sr FROM sale_return sr JOIN receipt r ON r.receipt_id = sr.receipt_id WHERE r.shop_id = fixture_shop;
    DELETE ri FROM receipt_item ri JOIN receipt r ON r.receipt_id = ri.receipt_id WHERE r.shop_id = fixture_shop;
    DELETE FROM receipt WHERE shop_id = fixture_shop;
    DELETE FROM cash_operation WHERE cash_operation_id IN (SELECT cash_operation_id FROM workshop_payment_ids);
    DROP TEMPORARY TABLE workshop_payment_ids;
    SET payment_ids_created = FALSE;
    DELETE FROM period_close WHERE shop_id = fixture_shop;
    DELETE FROM shop WHERE shop_id = fixture_shop;
    DELETE FROM product WHERE product_id = fixture_product;
    COMMIT;
    SET SESSION sql_safe_updates = saved_safe_updates;
END//

CREATE PROCEDURE sp_test_run()
BEGIN
    DECLARE fixture_shop, fixture_product INT DEFAULT NULL;
    DECLARE sku_token VARCHAR(64) DEFAULT CONCAT('TEST-', UUID());
    DECLARE fixture_at DATETIME DEFAULT '2026-11-27 12:00:00';
    DECLARE roster_at DATE DEFAULT '2026-11-01';
    DECLARE fixture_employee, fixture_client INT DEFAULT 1;
    DECLARE fixture_bonus_rate DECIMAL(5,2) DEFAULT 3;
    DECLARE sale_id, sale_cash_id, n INT;
    DECLARE q2_sales INT DEFAULT 0;
    DECLARE q2_at DATETIME;
    DECLARE assertion_ok BOOLEAN;
    DECLARE err VARCHAR(128);
    DECLARE balance, wine_balance, stopper_balance DECIMAL(12,3);
    DECLARE sale_total, sale_bonus DECIMAL(12,2);
    DECLARE before_failure JSON;
    DECLARE basket JSON;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        CALL sp_test_cleanup(fixture_shop, fixture_product);
        RESIGNAL;
    END;

    -- Q1+. Карта известна. Фильтр по полному номеру даёт её контакт с ведущими нулями.
    SELECT COUNT(*) INTO n FROM `client_card_contacts`
    WHERE `Номер бонусной карты` = '0099000001' AND `Электронная почта` = 'customer-01@wine-retail.invalid';
    CALL sp_test_assert('Q1+', n = 1, 'Найдена одна карточка с ожидаемым контактом');

    -- Q1-. Несуществующий номер карты не даёт результата.
    SELECT COUNT(*) INTO n FROM `client_card_contacts` WHERE `Номер бонусной карты` = '0099009999';
    CALL sp_test_assert('Q1-', n = 0, 'По отсутствующему номеру запрос вернул 0 строк');

    -- Q3+. Повторяем контрольную выборку для ALC-0001 по цене, запасу и продажам.
    SELECT COUNT(*) INTO n FROM `product_sales_summary`
    WHERE `Артикул` = 'ALC-0001' AND `Текущая цена, руб.` = 799 AND `Остаток по сети, ед.` = 90
      AND `Выручка, руб.` = 7990 AND `Продано, ед.` = 10 AND `Количество чеков` = 7
      AND `Количество поставщиков` = 1 AND `Категория спроса` = 'Низкий спрос' AND `Наличие` = 'Избыток';
    CALL sp_test_assert('Q3+', n = 1, 'ALC-0001: 799 руб., запас 90, 10 единиц в 7 чеках, выручка 7990 руб.');

    SELECT COUNT(*) INTO n FROM `product_sales_summary` WHERE `Артикул` = 'NO-SUCH-SKU';
    CALL sp_test_assert('Q3-', n = 0, 'Отсутствующий товар даёт пустой результат');

    -- P1+. Штат кассиров на дату, число и оклад сравниваются с учебными значениями.
    SELECT 'P1+' AS `Сценарий`, 'sp_get_staff_roster' AS `Процедура`,
           'Список работающих кассиров' AS `Что выводится`,
           roster_at AS `Дата`, 1 AS `Код должности`, 1 AS `Только работающие (1 или 0)`;
    CALL sp_get_staff_roster(roster_at, 1, 1, @staff, @payroll);
    CALL sp_test_assert('P1+', @staff = 10 AND @payroll = 650000, '10 кассиров, фонд 650000 руб.');
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_get_staff_roster(roster_at, -1, 1, @staff, @payroll);
    END;
    CALL sp_test_assert('P1-', err = 'Указанная должность не найдена', 'Неизвестный код должности отклонён');

    INSERT INTO shop (name, apartment_id) VALUES (CONCAT('Учебное испытание ', sku_token), 1);
    SET fixture_shop = LAST_INSERT_ID();

    -- T1. Положительный ввод нормализуется, пустой получает конкретный SIGNAL.
    INSERT INTO product (name, sku, barcode) VALUES ('Товар для испытания T1', CONCAT('  ', LOWER(sku_token), '  '), ' 0000012345 ');
    SET fixture_product = LAST_INSERT_ID();
    -- Подзапросы вычисляем отдельно от CALL для совместимости с MariaDB.
    SELECT EXISTS(SELECT 1 FROM product WHERE product_id = fixture_product
        AND BINARY sku = BINARY UPPER(sku_token) AND barcode = '0000012345')
    INTO assertion_ok;
    CALL sp_test_assert('T1+', assertion_ok,
        'Артикул нормализован, нули штрихкода сохранены');
    SET err = NULL;
    BEGIN
        DECLARE EXIT HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        START TRANSACTION;
        INSERT INTO product (name, sku) VALUES ('Товар с пустым артикулом', '   ');
    END;
    ROLLBACK;
    CALL sp_test_assert('T1-', err = 'Укажите артикул товара', 'Пустой артикул отклонён T1');

    INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date) VALUES
        (1, fixture_shop, 1, 1, 90, fixture_at - INTERVAL 1 DAY),
        (1, fixture_shop, 2, 1, 100, fixture_at - INTERVAL 1 DAY),
        (101, fixture_shop, 1, 1, 14, fixture_at - INTERVAL 1 DAY),
        (102, fixture_shop, 2, 1, 8, fixture_at - INTERVAL 1 DAY);

    -- Q2. Пять продаж штопора по 390 руб. вне периода сверки P3.
    SET q2_at = fixture_at - INTERVAL 1 HOUR;
    SET basket = JSON_ARRAY(JSON_OBJECT('product_id', 101, 'warehouse_type_id', 1, 'quantity', 1));
    WHILE q2_sales < 4 DO
        CALL sp_create_sale(fixture_shop, fixture_employee, basket, NULL, q2_at, 0,
            sale_id, sale_total, balance, sale_bonus);
        SET q2_sales = q2_sales + 1;
    END WHILE;
    SELECT COUNT(*) INTO n FROM shop_sales_summary WHERE `Код магазина` = fixture_shop;
    CALL sp_test_assert('Q2-', n = 0, 'Магазин с четырьмя чеками отсутствует в отчёте');

    CALL sp_create_sale(fixture_shop, fixture_employee, basket, NULL, q2_at, 0,
        sale_id, sale_total, balance, sale_bonus);
    SELECT COUNT(*) INTO n FROM shop_sales_summary
    WHERE `Код магазина` = fixture_shop AND `Количество чеков` = 5 AND `Выручка, руб.` = 1950
      AND `Адрес магазина` = 'Россия, Москва, Учебная улица 01, д. Т-101, пом. Т-ПОМ-01';
    CALL sp_test_assert('Q2+', n = 1, 'В отчёте пять чеков на 1950 руб. и адрес тестового магазина');

    -- T2+. Прямой расход 1 шт. из 90. Читаем остаток в транзакции и откатываем пробу.
    START TRANSACTION;
    INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
    VALUES (1, fixture_shop, 1, 3, 1, fixture_at);
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO balance
    FROM stock_operation WHERE product_id = 1 AND shop_id = fixture_shop AND warehouse_type_id = 1;
    ROLLBACK;
    CALL sp_test_assert('T2+', balance = 89, 'Расход 1 единицы был принят, остаток 89; проба отменена');

    -- T2-. Во втором складе достаточно запасов, но на выбранном не хватает одной единицы.
    SET err = NULL;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
        VALUES (1, fixture_shop, 1, 3, 91, fixture_at);
    END;
    ROLLBACK;
    CALL sp_test_assert('T2-', err = 'Расход превышает остаток на выбранном складе', 'Запас соседнего склада не учитывается');

    -- P2+. Две позиции с разных складов: 799 + (250 × 2 × 95%) = 1274.
    SET basket = JSON_ARRAY(JSON_OBJECT('product_id', 1, 'warehouse_type_id', 1, 'quantity', 1),
                           JSON_OBJECT('product_id', 102, 'warehouse_type_id', 2, 'quantity', 2, 'discount_percent', 5));
    SELECT 'P2+' AS `Сценарий`, 'sp_create_sale' AS `Процедура`,
           'Входные данные продажи. Цены подставляются из БД' AS `Что выводится`,
           fixture_shop AS `Код магазина`, fixture_employee AS `Код сотрудника`,
           basket AS `Корзина JSON`, fixture_client AS `Код клиента`,
           fixture_at AS `Дата продажи`, fixture_bonus_rate AS `Ставка бонусов, %`;
    CALL sp_create_sale(fixture_shop, fixture_employee, basket, fixture_client, fixture_at, fixture_bonus_rate,
        sale_id, sale_total, balance, sale_bonus);
    SELECT cash_operation_id INTO sale_cash_id FROM receipt WHERE receipt_id = sale_id;
    SELECT sale_id IS NOT NULL AND sale_total = 1274 AND balance IS NULL AND sale_bonus = 38.22
        AND EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = sale_cash_id AND amount = 1274)
        AND (SELECT COUNT(*) FROM receipt_item WHERE receipt_id = sale_id) = 2
        AND (SELECT COUNT(*) FROM stock_operation so JOIN receipt_item ri ON ri.receipt_item_id = so.receipt_item_id
             WHERE ri.receipt_id = sale_id AND so.operation_type = 0) = 2
        AND EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = sale_id AND amount = 38.22)
    INTO assertion_ok;
    CALL sp_test_assert('P2+', assertion_ok, 'Один чек, две позиции, оплата 1274 руб., два расхода, бонус 38,22');

    SET before_failure = JSON_ARRAY((SELECT COUNT(*) FROM receipt), (SELECT COUNT(*) FROM receipt_item),
        (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM stock_operation), (SELECT COUNT(*) FROM bonus_operation));
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_create_sale(fixture_shop, fixture_employee,
            JSON_ARRAY(JSON_OBJECT('product_id', 1, 'warehouse_type_id', 1, 'quantity', 1),
                       JSON_OBJECT('product_id', 102, 'warehouse_type_id', 2, 'quantity', 9)),
            fixture_client, fixture_at + INTERVAL 1 MINUTE, fixture_bonus_rate, @unused, @amount, @left_qty, @bonus);
    END;
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO wine_balance
    FROM stock_operation WHERE shop_id = fixture_shop AND product_id = 1 AND warehouse_type_id = 1;
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO stopper_balance
    FROM stock_operation WHERE shop_id = fixture_shop AND product_id = 102 AND warehouse_type_id = 2;
    SELECT err = 'Расход превышает остаток на выбранном складе'
        AND wine_balance = 89 AND stopper_balance = 6
        AND before_failure = JSON_ARRAY((SELECT COUNT(*) FROM receipt), (SELECT COUNT(*) FROM receipt_item),
            (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM stock_operation), (SELECT COUNT(*) FROM bonus_operation))
    INTO assertion_ok;
    CALL sp_test_assert('P2-', assertion_ok, 'Продажа откатилась. На складах осталось 89 ед. вина и 6 пробок');

    -- T3+. Изменяем тестовую внутреннюю пару «чек — оплата», затем возвращаем исходную сумму.
    UPDATE receipt SET total_amount = 1275 WHERE receipt_id = sale_id;
    SELECT EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = sale_cash_id AND amount = 1275)
        AND EXISTS (SELECT 1 FROM audit_log WHERE receipt_id = sale_id AND event_code = 'CASH_SYNC')
    INTO assertion_ok;
    CALL sp_test_assert('T3+', assertion_ok, 'Учётная оплата синхронизирована до 1275 руб.; есть событие CASH_SYNC');

    -- P3-. Сначала проверяем отказ при расхождении, затем восстанавливаем сумму.
    SELECT 'P3-' AS `Сценарий`, 'sp_close_period' AS `Процедура`,
           'Итоги сверки и журнал с отклонённым чеком' AS `Что выводится`,
           fixture_at AS `Начало периода`, fixture_at AS `Конец периода`,
           fixture_shop AS `Код магазина`, NULL AS `Код региона`,
           NULL AS `Код поставщика`, 'POST' AS `Режим`;
    CALL sp_close_period(fixture_at, fixture_at, fixture_shop, NULL, NULL, 'POST',
        @nr, @nl, @sum, @diff, @errors, @warn);
    SELECT @nr = 0 AND @errors = 1 AND @diff = 2
        AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id = sale_id AND period_close_run_id IS NULL)
        AND EXISTS (SELECT 1 FROM audit_log WHERE receipt_id = sale_id
                    AND event_code = 'RECEIPT_REJECTED'
                    AND message_text = 'Расходятся суммы строк, чека или оплаты')
    INTO assertion_ok;
    CALL sp_test_assert('P3-', assertion_ok, 'Чек отклонён из-за расхождения 2 руб. В журнале RECEIPT_REJECTED');

    UPDATE receipt SET total_amount = 1274 WHERE receipt_id = sale_id;

    -- P3+. POST действительно проводит чистый чек, а не только рассчитывает отчёт.
    SELECT 'P3+' AS `Сценарий`, 'sp_close_period' AS `Процедура`,
           'Итоги сверки и журнал с проведённым чеком' AS `Что выводится`,
           fixture_at AS `Начало периода`, fixture_at AS `Конец периода`,
           fixture_shop AS `Код магазина`, NULL AS `Код региона`,
           NULL AS `Код поставщика`, 'POST' AS `Режим`;
    CALL sp_close_period(fixture_at, fixture_at, fixture_shop, NULL, NULL, 'POST',
        @nr, @nl, @sum, @diff, @errors, @warn);
    SELECT @nr = 1 AND @nl = 2 AND @sum = 1274 AND @diff = 0 AND @errors = 0 AND @warn = 0
        AND EXISTS (SELECT 1 FROM receipt r JOIN audit_log a ON a.run_id = r.period_close_run_id
                    AND a.receipt_id = r.receipt_id AND a.event_code = 'RECEIPT_POSTED' WHERE r.receipt_id = sale_id)
    INTO assertion_ok;
    CALL sp_test_assert('P3+', assertion_ok, 'Проведён один чек на 1274 руб.; две строки, журнал RECEIPT_POSTED');

    -- T3-. Значение положительное: отказ обязан прийти из T3, не из CHECK.
    SET err = NULL;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        UPDATE receipt SET total_amount = 1276 WHERE receipt_id = sale_id;
    END;
    SELECT err = 'Чек зарегистрирован при закрытии периода'
        AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id = sale_id AND total_amount = 1274)
        AND EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = sale_cash_id AND amount = 1274)
    INTO assertion_ok;
    ROLLBACK;
    CALL sp_test_assert('T3-', assertion_ok, 'Триггер запретил изменение проведённого чека; оплата сохранилась');

    CALL sp_test_cleanup(fixture_shop, fixture_product);
END//

CREATE PROCEDURE sp_test_finish()
BEGIN
    DECLARE v_total, v_failed INT;
    SELECT COUNT(*), COALESCE(SUM(result = 'FAIL'), 0) INTO v_total, v_failed FROM workshop_results;
    IF v_total <> 18 OR v_failed > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверки БД не пройдены. См. протокол.';
    END IF;
END//

DELIMITER ;

CALL sp_test_run();
SELECT test_id AS `Сценарий`, result AS `Результат`, observation AS `Что проверено`,
       CASE LEFT(test_id, 2)
           WHEN 'Q1' THEN 'client_card_contacts'
           WHEN 'Q2' THEN 'shop_sales_summary'
           WHEN 'Q3' THEN 'product_sales_summary'
           WHEN 'P1' THEN 'sp_get_staff_roster'
           WHEN 'P2' THEN 'sp_create_sale'
           WHEN 'P3' THEN 'sp_close_period'
           WHEN 'T1' THEN 'trg_product_normalize_bi'
           WHEN 'T2' THEN 'trg_stock_guard_bi'
           WHEN 'T3' THEN 'trg_receipt_cash_au'
       END AS `Объект БД`
FROM workshop_results ORDER BY seq;
SELECT COUNT(*) AS `Тестов`, SUM(result = 'PASS') AS `Пройдено`, SUM(result = 'FAIL') AS `Ошибок`
FROM workshop_results;
DROP PROCEDURE sp_test_run;
DROP PROCEDURE sp_test_cleanup;
DROP PROCEDURE sp_test_assert;
CALL sp_test_finish();
DROP PROCEDURE sp_test_finish;
DROP TEMPORARY TABLE workshop_results;
