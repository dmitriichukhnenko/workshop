-- Учебное ядро: ровно три запроса (именованные представления), три процедуры и три триггера.
-- Порядок: 04_schema.sql -> 06_logic.sql -> 05_data.sql -> 07_tests.sql.
-- P2 регистрирует внутренний учёт; банк, ККТ, ЕГАИС и проверка права продажи работают вне БД.
-- Роли кассы вызывают процедуры; прямой DML предназначен для администратора и учебных испытаний.
SET NAMES utf8mb4;
USE wine_retail;

-- Q1. Кассир: найти контакты по номеру бонусной карты (JOIN, WHERE, ORDER BY).
CREATE OR REPLACE SQL SECURITY INVOKER VIEW `client_card_contacts` AS
SELECT
    CONCAT_WS(' ', c.surname, c.first_name, NULLIF(c.patronymic, '')) AS `ФИО клиента`,
    c.bonus_card_number AS `Номер бонусной карты`,
    DATE_FORMAT(c.birth_date, '%d.%m.%Y') AS `Дата рождения`,
    CASE c.gender
        WHEN 1 THEN 'Мужской'
        WHEN 2 THEN 'Женский'
        ELSE 'Не указан'
    END AS `Пол`,
    ct.phone_number AS `Телефон`,
    ct.email AS `Электронная почта`
FROM client AS c
LEFT JOIN contact AS ct ON ct.client_id = c.client_id
WHERE c.bonus_card_number IS NOT NULL
ORDER BY c.surname, c.first_name, c.patronymic, c.client_id;

-- Q2. Управляющий: сравнить магазины по чистой выручке и числу чеков.
-- Сначала считаем товарные количества на чек, иначе JOIN размножит оплату.
-- В отчёте остаются магазины с пятью и более оплаченными чеками без полного возврата.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW shop_sales_summary AS
SELECT s.shop_id AS `Код магазина`, s.name AS `Магазин`,
       CONCAT_WS(', ', ctry.name, NULLIF(rg.name, town.name), town.name, st.name,
                 CONCAT('д. ', h.number), CONCAT('пом. ', a.number)) AS `Адрес магазина`,
       COUNT(*) AS `Количество чеков`,
       SUM(COALESCE(line_totals.sold_quantity, 0)) AS `Продано, ед.`,
       SUM(c.amount) AS `Выручка, руб.`,
       ROUND(AVG(c.amount), 2) AS `Средний чек, руб.`
FROM shop s
JOIN apartment a ON a.apartment_id = s.apartment_id
JOIN house h ON h.house_id = a.house_id
JOIN street st ON st.street_id = h.street_id
JOIN settlement town ON town.settlement_id = st.settlement_id
JOIN region rg ON rg.region_id = town.region_id
JOIN country ctry ON ctry.country_id = rg.country_id
JOIN receipt r ON r.shop_id = s.shop_id
JOIN cash_operation c ON c.cash_operation_id = r.cash_operation_id AND c.operation_type = 1
LEFT JOIN sale_return sr ON sr.receipt_id = r.receipt_id
LEFT JOIN (
    SELECT receipt_id, SUM(quantity) AS sold_quantity FROM receipt_item GROUP BY receipt_id
) line_totals ON line_totals.receipt_id = r.receipt_id
WHERE sr.receipt_id IS NULL
GROUP BY s.shop_id, s.name, ctry.name, rg.name, town.name, st.name, h.number, a.number
HAVING COUNT(*) >= 5;

-- Q3. Владелец и товаровед: спрос, запас и выручка по ассортименту всей сети.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW `product_sales_summary` AS
WITH sales AS (
    SELECT
        ri.product_id,
        SUM(ri.quantity) AS sold_qty,
        SUM(ri.total_amount) AS revenue,
        COUNT(DISTINCT ri.receipt_id) AS receipt_count
    FROM receipt_item AS ri
    WHERE NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = ri.receipt_id)
    GROUP BY ri.product_id
),

suppliers AS (
    SELECT
        sp.product_id,
        COUNT(DISTINCT sp.supplier_id) AS supplier_count,
        GROUP_CONCAT(
            DISTINCT s.legal_name
            ORDER BY s.legal_name
            SEPARATOR ', '
        ) AS supplier_list
    FROM supplier_product AS sp
    JOIN supplier AS s ON s.supplier_id = sp.supplier_id
    GROUP BY sp.product_id
),

stock AS (
    SELECT
        so.product_id,
        SUM(
            CASE
                WHEN so.operation_type IN (1, 2) THEN so.quantity
                WHEN so.operation_type IN (0, 3) THEN -so.quantity
                ELSE 0
            END
        ) AS stock_qty
    FROM stock_operation AS so
    GROUP BY so.product_id
)

SELECT
    p.name AS `Наименование товара`,
    p.sku AS `Артикул`,
    p.barcode AS `Штрихкод`,

    (
        SELECT pp.price
        FROM product_price AS pp
        WHERE pp.product_id = p.product_id
          AND pp.price_date <= NOW()
        ORDER BY pp.price_date DESC, pp.product_price_id DESC
        LIMIT 1
    ) AS `Текущая цена, руб.`,

    COALESCE(su.supplier_count, 0) AS `Количество поставщиков`,
    COALESCE(su.supplier_list, 'Не указаны') AS `Поставщики`,
    COALESCE(st.stock_qty, 0) AS `Остаток по сети, ед.`,
    COALESCE(sa.sold_qty, 0) AS `Продано, ед.`,
    COALESCE(sa.revenue, 0) AS `Выручка, руб.`,
    COALESCE(sa.receipt_count, 0) AS `Количество чеков`,

    RANK() OVER (
        ORDER BY COALESCE(sa.revenue, 0) DESC
    ) AS `Место по выручке`,

    -- Уровень спроса определяем по количеству единиц в продажах без полного возврата.
    CASE
        WHEN COALESCE(sa.sold_qty, 0) = 0 THEN 'Нет продаж'
        WHEN sa.sold_qty >= 50 THEN 'Высокий спрос'
        WHEN sa.sold_qty >= 20 THEN 'Средний спрос'
        ELSE 'Низкий спрос'
    END AS `Категория спроса`,

    CASE
        WHEN COALESCE(st.stock_qty, 0) <= 0 THEN 'Нет в наличии'
        WHEN st.stock_qty <= 5 THEN 'Заканчивается'
        WHEN st.stock_qty >= 50 THEN 'Избыток'
        ELSE 'В наличии'
    END AS `Наличие`

FROM product AS p
LEFT JOIN sales AS sa ON sa.product_id = p.product_id
LEFT JOIN suppliers AS su ON su.product_id = p.product_id
LEFT JOIN stock AS st ON st.product_id = p.product_id
ORDER BY COALESCE(sa.revenue, 0) DESC, p.name;

DELIMITER //

-- P1. Сотрудники на выбранную дату, их численность и сумма окладов. Можно указать должность.
DROP PROCEDURE IF EXISTS sp_get_staff_roster;
CREATE PROCEDURE `sp_get_staff_roster`(
    IN  p_as_of_date               DATE,
    IN  p_job_position_id       INT,
    IN  p_active_only TINYINT,
    OUT p_employee_count        INT,
    OUT p_total_payroll        DECIMAL(12,2)
)
    READS SQL DATA
BEGIN
    DECLARE v_as_of_date DATE;
    DECLARE v_active_only TINYINT;

    SET v_as_of_date = COALESCE(p_as_of_date, CURDATE());
    SET v_active_only = COALESCE(p_active_only, 1);
    SET p_employee_count = 0;
    SET p_total_payroll = 0;

    IF v_as_of_date > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Дата расписания не может быть в будущем';
    END IF;

    IF v_active_only NOT IN (0, 1) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Только работающие: допустимы 0, 1 или NULL';
    END IF;

    IF p_job_position_id IS NOT NULL AND
       NOT EXISTS (
           SELECT 1 FROM job_position jp
           WHERE jp.job_position_id = p_job_position_id
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Указанная должность не найдена';
    END IF;

    SELECT
        e.employee_id AS `Код сотрудника`,
        CONCAT_WS(' ', e.surname, e.first_name, e.patronymic) AS `ФИО сотрудника`,
        jp.name AS `Должность`,
        jp.salary AS `Оклад, руб.`,
        CASE e.gender
            WHEN 1 THEN 'Мужской'
            WHEN 2 THEN 'Женский'
            ELSE 'Не указан'
        END AS `Пол`,
        e.employment_date AS `Дата приёма`,
        e.dismissal_date AS `Дата увольнения`,
        GREATEST(0, TIMESTAMPDIFF(
            YEAR,
            e.employment_date,
            LEAST(v_as_of_date, COALESCE(e.dismissal_date, v_as_of_date))
        )) AS `Стаж, лет`,
        CASE
            WHEN e.employment_date > v_as_of_date THEN 'Ещё не принят'
            WHEN e.dismissal_date IS NOT NULL AND e.dismissal_date < v_as_of_date
                THEN 'Уволен'
            ELSE 'Работает'
        END AS `Статус занятости`
    FROM employee e
    JOIN job_position jp ON jp.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR e.job_position_id = p_job_position_id)
      AND (v_active_only = 0 OR (
          e.employment_date <= v_as_of_date
          AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_as_of_date)
      ))
    ORDER BY jp.name, e.surname, e.first_name, e.employee_id;

    SELECT
        COUNT(*),
        COALESCE(SUM(jp.salary), 0)
    INTO p_employee_count, p_total_payroll
    FROM employee e
    JOIN job_position jp ON jp.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR e.job_position_id = p_job_position_id)
      AND (v_active_only = 0 OR (
          e.employment_date <= v_as_of_date
          AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_as_of_date)
      ));
END//

-- P2. Чек и все его строки проводятся одной транзакцией.
-- p_stock_after содержит остаток выбранного склада для вызова с одной строкой.
-- Для корзины с несколькими строками это значение NULL. Движения видны по номеру чека.
CREATE PROCEDURE sp_create_sale(
    IN p_shop_id INT, IN p_employee_id INT, IN p_items JSON,
    IN p_client_id INT, IN p_sold_at DATETIME, IN p_bonus_rate DECIMAL(5,2),
    OUT p_receipt_id INT, OUT p_total_amount DECIMAL(12,2),
    OUT p_stock_after DECIMAL(12,3), OUT p_bonus_earned DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_sold_at DATETIME;
    DECLARE v_rate DECIMAL(5,2);
    DECLARE v_has_card BOOLEAN DEFAULT FALSE;
    DECLARE v_receipt_id, v_payment_id INT;
    DECLARE v_item_count, v_item_index INT;
    DECLARE v_item, v_product_json, v_warehouse_json, v_quantity_json, v_discount_json JSON;
    DECLARE v_has_discount, v_invalid_item BOOLEAN;
    DECLARE v_total DECIMAL(12,2);
    DECLARE v_bonus DECIMAL(12,2);
    DECLARE v_balance DECIMAL(12,3);
    DECLARE v_tx BOOLEAN DEFAULT FALSE;
    DECLARE v_temp BOOLEAN DEFAULT FALSE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        IF v_temp THEN DROP TEMPORARY TABLE tmp_wine_basket; END IF;
        RESIGNAL;
    END;

    SET p_receipt_id = NULL, p_total_amount = NULL, p_stock_after = NULL, p_bonus_earned = NULL;
    SET v_sold_at = COALESCE(p_sold_at, NOW()), v_rate = COALESCE(p_bonus_rate, 0);
    IF v_sold_at > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Момент продажи не может быть в будущем';
    END IF;
    IF v_rate NOT BETWEEN 0 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Процент бонусов должен быть от 0 до 100';
    END IF;

    IF COALESCE(JSON_VALID(p_items), 0) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
    END IF;
    SET v_item_count = JSON_LENGTH(p_items);
    IF JSON_TYPE(p_items) <> 'ARRAY' OR v_item_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
    END IF;

    -- Проверяем всю корзину до открытия транзакции и преобразования в типы строк чека.
    SET v_item_index = 0;
    WHILE v_item_index < v_item_count DO
        SET v_item = JSON_EXTRACT(p_items, CONCAT('$[', v_item_index, ']'));
        SET v_has_discount = JSON_CONTAINS_PATH(v_item, 'one', '$.discount_percent'),
            v_product_json = JSON_EXTRACT(v_item, '$.product_id'),
            v_warehouse_json = JSON_EXTRACT(v_item, '$.warehouse_type_id'),
            v_quantity_json = JSON_EXTRACT(v_item, '$.quantity'),
            v_discount_json = JSON_EXTRACT(v_item, '$.discount_percent');

        SELECT COUNT(*) INTO v_invalid_item
        FROM (
            SELECT CASE WHEN JSON_TYPE(v_product_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_product_json) AS DECIMAL(65,30)) END AS product_id,
                   CASE WHEN JSON_TYPE(v_warehouse_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_warehouse_json) AS DECIMAL(65,30)) END AS warehouse_type_id,
                   CASE WHEN JSON_TYPE(v_quantity_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_quantity_json) AS DECIMAL(65,30)) END AS quantity,
                   CASE WHEN JSON_TYPE(v_discount_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_discount_json) AS DECIMAL(65,30)) END AS discount_percent
        ) AS item
        WHERE COALESCE(JSON_TYPE(v_item), '') <> 'OBJECT' OR JSON_LENGTH(v_item) <> 3 + v_has_discount
           OR product_id IS NULL OR product_id NOT BETWEEN 1 AND 2147483647 OR product_id <> TRUNCATE(product_id, 0)
           OR warehouse_type_id IS NULL OR warehouse_type_id NOT BETWEEN 1 AND 2147483647
           OR warehouse_type_id <> TRUNCATE(warehouse_type_id, 0)
           OR quantity IS NULL OR quantity NOT BETWEEN 0.001 AND 999999999.999 OR quantity <> TRUNCATE(quantity, 3)
           OR (v_has_discount AND (discount_percent IS NULL OR discount_percent NOT BETWEEN 0 AND 10
                                   OR discount_percent <> TRUNCATE(discount_percent, 2)));
        IF v_invalid_item THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
        END IF;
        SET v_item_index = v_item_index + 1;
    END WHILE;

    -- SET TRANSACTION отклонит вызов внутри уже открытой транзакции.
    -- Это предохраняет транзакцию вызывающего от неявной фиксации.
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SET v_tx = TRUE;

    IF NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Магазин не найден';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM employee
                   WHERE employee_id = p_employee_id AND employment_date <= DATE(v_sold_at)
                     AND (dismissal_date IS NULL OR dismissal_date >= DATE(v_sold_at))) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сотрудник не состоял в штате на дату продажи';
    END IF;
    IF p_client_id IS NOT NULL THEN
        BEGIN
            DECLARE EXIT HANDLER FOR NOT FOUND
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Клиент не найден';
            SELECT bonus_card_number IS NOT NULL INTO v_has_card
            FROM client WHERE client_id = p_client_id LOCK IN SHARE MODE;
        END;
    END IF;
    SET v_rate = IF(v_has_card, v_rate, 0);

    CREATE TEMPORARY TABLE tmp_wine_basket (
        seq INT NOT NULL PRIMARY KEY,
        product_id INT NOT NULL,
        warehouse_type_id INT NOT NULL,
        quantity DECIMAL(12,3) NOT NULL,
        discount_percent DECIMAL(5,2) NOT NULL,
        unit_price DECIMAL(12,2),
        line_total DECIMAL(12,2)
    ) ENGINE=InnoDB;
    SET v_temp = TRUE;

    SET v_item_index = 0;
    WHILE v_item_index < v_item_count DO
        SET v_item = JSON_EXTRACT(p_items, CONCAT('$[', v_item_index, ']'));
        INSERT INTO tmp_wine_basket (seq, product_id, warehouse_type_id, quantity, discount_percent)
        VALUES (v_item_index + 1,
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.product_id')) AS DECIMAL(10,0)),
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.warehouse_type_id')) AS DECIMAL(10,0)),
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.quantity')) AS DECIMAL(12,3)),
                COALESCE(CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.discount_percent')) AS DECIMAL(5,2)), 0));
        SET v_item_index = v_item_index + 1;
    END WHILE;

    -- До чтения прайса и вставки строк захватываем исключительные блокировки
    -- товаров в порядке PK. Иначе две кассы могут одновременно повышать S-блокировку до X.
    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_product, v_locked_product INT;
        DECLARE products CURSOR FOR
            SELECT DISTINCT product_id FROM tmp_wine_basket ORDER BY product_id;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

        OPEN products;
        lock_products: LOOP
            FETCH products INTO v_product;
            IF v_done THEN LEAVE lock_products; END IF;
            BEGIN
                DECLARE EXIT HANDLER FOR NOT FOUND
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Номенклатура не найдена';
                SELECT product_id INTO v_locked_product FROM product WHERE product_id = v_product FOR UPDATE;
            END;
        END LOOP;
        CLOSE products;
    END;
    UPDATE tmp_wine_basket b SET unit_price = (
        SELECT pp.price FROM product_price pp
        WHERE pp.product_id = b.product_id AND pp.price_date <= v_sold_at
        ORDER BY pp.price_date DESC LIMIT 1
    ) WHERE b.seq BETWEEN 1 AND v_item_count;
    IF EXISTS (SELECT 1 FROM tmp_wine_basket b LEFT JOIN warehouse_type w USING (warehouse_type_id)
               WHERE w.warehouse_type_id IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Вид склада не найден';
    END IF;
    IF EXISTS (SELECT 1 FROM tmp_wine_basket WHERE unit_price IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'На момент продажи цена не установлена';
    END IF;
    IF EXISTS (
        SELECT 1 FROM tmp_wine_basket b JOIN product p ON p.product_id = b.product_id
        WHERE b.discount_percent > p.max_discount_percent
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Скидка превышает лимит товара';
    END IF;

    UPDATE tmp_wine_basket
    SET line_total = ROUND(unit_price * quantity * (100 - discount_percent) / 100, 2)
    WHERE seq BETWEEN 1 AND v_item_count;
    IF EXISTS (SELECT 1 FROM tmp_wine_basket WHERE line_total <= 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'После округления сумма строки должна быть положительной';
    END IF;
    SELECT SUM(line_total) INTO v_total FROM tmp_wine_basket;
    SET v_bonus = ROUND(v_total * v_rate / 100, 2);

    INSERT INTO cash_operation (operation_type, amount, basis, operation_date)
    VALUES (1, v_total, CONCAT('Оплата продажи в магазине №', p_shop_id), v_sold_at);
    SET v_payment_id = LAST_INSERT_ID();

    INSERT INTO receipt (employee_id, cash_operation_id, shop_id, created_at, total_amount, bonus_rate)
    VALUES (p_employee_id, v_payment_id, p_shop_id, v_sold_at, v_total, v_rate);
    SET v_receipt_id = LAST_INSERT_ID();

    -- T2 проверяет доступный остаток под уже захваченной блокировкой товара.
    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_product, v_warehouse, v_line_id INT;
        DECLARE v_quantity DECIMAL(12,3);
        DECLARE v_discount DECIMAL(5,2);
        DECLARE v_price, v_line_total DECIMAL(12,2);
        DECLARE basket CURSOR FOR
            SELECT product_id, warehouse_type_id, quantity, discount_percent, unit_price, line_total
            FROM tmp_wine_basket ORDER BY product_id, warehouse_type_id, seq;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

        OPEN basket;
        write_lines: LOOP
            FETCH basket INTO v_product, v_warehouse, v_quantity, v_discount, v_price, v_line_total;
            IF v_done THEN LEAVE write_lines; END IF;

            INSERT INTO receipt_item
                (receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, discount_percent, total_amount)
            VALUES (v_receipt_id, v_product, v_warehouse, v_quantity, v_price, v_discount, v_line_total);
            SET v_line_id = LAST_INSERT_ID();

            INSERT INTO stock_operation
                (product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
            VALUES (v_product, p_shop_id, v_warehouse, v_line_id, 0, v_quantity, v_sold_at);
        END LOOP;
        CLOSE basket;

        IF v_item_count = 1 THEN
            SELECT SUM(CASE WHEN operation_type IN (1, 2) THEN quantity ELSE -quantity END)
            INTO v_balance
            FROM stock_operation
            WHERE product_id = v_product AND shop_id = p_shop_id AND warehouse_type_id = v_warehouse
            LOCK IN SHARE MODE;
        END IF;
    END;

    IF v_bonus > 0 THEN
        INSERT INTO bonus_operation (client_id, receipt_id, operation_type, amount, operation_date)
        VALUES (p_client_id, v_receipt_id, 1, v_bonus, v_sold_at);
    END IF;

    DROP TEMPORARY TABLE tmp_wine_basket;
    SET v_temp = FALSE;
    COMMIT;
    SET v_tx = FALSE;
    SET p_receipt_id = v_receipt_id, p_total_amount = v_total, p_stock_after = v_balance,
        p_bonus_earned = v_bonus;
END//

-- P3. Сверка продаж. PREVIEW только журналирует; POST также закрывает чистые чеки.
-- Сомнительный чек не проводится. Касса, строки, склад и бонусы не переписываются.
-- Фильтр поставщика отбирает ассортимент из supplier_product, а не партию поставки.
-- p_adjustment_amount — величина обнаруженных расхождений, не сумма внесённых правок.
CREATE PROCEDURE sp_close_period(
    IN p_period_start DATETIME, IN p_period_end DATETIME,
    IN p_shop_id INT, IN p_region_id INT, IN p_supplier_id INT, IN p_mode VARCHAR(12),
    OUT p_receipt_count INT, OUT p_item_count INT, OUT p_sales_amount DECIMAL(12,2),
    OUT p_adjustment_amount DECIMAL(12,2), OUT p_error_count INT, OUT p_warning_count INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_mode VARCHAR(12);
    DECLARE v_run_id CHAR(36);
    DECLARE v_receipt_id, v_payment_id, v_line_count, v_bad_stock INT;
    DECLARE v_started, v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_created_at, v_paid_at DATETIME;
    DECLARE v_previous_run CHAR(36);
    DECLARE v_header, v_payment, v_lines, v_line_diff, v_difference DECIMAL(24,2);
    DECLARE v_payment_type TINYINT;
    DECLARE v_reason VARCHAR(100);

    DECLARE receipts CURSOR FOR
        SELECT r.receipt_id
        FROM receipt r
        WHERE r.created_at BETWEEN p_period_start AND p_period_end
          AND (p_shop_id IS NULL OR r.shop_id = p_shop_id)
          AND (p_region_id IS NULL OR EXISTS (
              SELECT 1 FROM shop s JOIN apartment a ON a.apartment_id = s.apartment_id
              JOIN house h ON h.house_id = a.house_id JOIN street st ON st.street_id = h.street_id
              JOIN settlement n ON n.settlement_id = st.settlement_id
              WHERE s.shop_id = r.shop_id AND n.region_id = p_region_id
          ))
          AND (p_supplier_id IS NULL OR EXISTS (
              SELECT 1 FROM receipt_item ri JOIN supplier_product sp ON sp.product_id = ri.product_id
              WHERE ri.receipt_id = r.receipt_id AND sp.supplier_id = p_supplier_id
          ))
        ORDER BY r.receipt_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_started THEN ROLLBACK; END IF;
        RESIGNAL;
    END;

    SET p_receipt_count = 0, p_item_count = 0, p_sales_amount = 0,
        p_adjustment_amount = 0, p_error_count = 0, p_warning_count = 0;
    SET v_mode = UPPER(TRIM(COALESCE(p_mode, 'PREVIEW'))), v_run_id = UUID();
    IF p_period_start IS NULL OR p_period_end IS NULL OR p_period_start > p_period_end
       OR p_period_end > NOW() OR p_period_end > p_period_start + INTERVAL 366 DAY THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Недопустимые границы отчётного периода';
    END IF;
    IF v_mode NOT IN ('PREVIEW', 'POST') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Режим должен быть PREVIEW или POST';
    END IF;
    IF (p_shop_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id))
       OR (p_region_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM region WHERE region_id = p_region_id))
       OR (p_supplier_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier WHERE supplier_id = p_supplier_id)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Не найден магазин, регион или поставщик';
    END IF;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SET v_started = TRUE;
    INSERT INTO period_close (run_id, period_start, period_end, shop_id, region_id, supplier_id, mode, closed_at)
    VALUES (v_run_id, p_period_start, p_period_end, p_shop_id, p_region_id, p_supplier_id, v_mode, NOW());

    OPEN receipts;
    check_receipts: LOOP
        FETCH receipts INTO v_receipt_id;
        IF v_done THEN LEAVE check_receipts; END IF;
        SET v_created_at = NULL;
        BEGIN
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_created_at = NULL;
            SELECT created_at, total_amount, cash_operation_id, period_close_run_id
            INTO v_created_at, v_header, v_payment_id, v_previous_run
            FROM receipt WHERE receipt_id = v_receipt_id FOR UPDATE;
        END;
        IF v_created_at IS NULL OR EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = v_receipt_id) THEN
            ITERATE check_receipts;
        END IF;
        IF v_previous_run IS NOT NULL THEN
            INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
            VALUES (v_run_id, v_receipt_id, 'WARN', 'ALREADY_REGISTERED', 'Чек уже проведён');
            SET p_warning_count = p_warning_count + 1;
            ITERATE check_receipts;
        END IF;

        SET v_payment = NULL;
        BEGIN
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_payment = NULL;
            SELECT operation_type, amount, operation_date INTO v_payment_type, v_payment, v_paid_at
            FROM cash_operation WHERE cash_operation_id = v_payment_id FOR UPDATE;
        END;
        SELECT COUNT(*), COALESCE(SUM(i.expected_amount), 0),
               COALESCE(SUM(ABS(i.total_amount - i.expected_amount)), 0),
               COALESCE(SUM(so.stock_operation_id IS NULL), 0)
        INTO v_line_count, v_lines, v_line_diff, v_bad_stock
        FROM (
            SELECT ri.*, ROUND(ri.quantity * ri.catalog_unit_price * (100 - ri.discount_percent) / 100, 2) AS expected_amount
            FROM receipt_item ri WHERE ri.receipt_id = v_receipt_id
        ) i
        JOIN receipt r ON r.receipt_id = i.receipt_id
        LEFT JOIN stock_operation so ON so.receipt_item_id = i.receipt_item_id AND so.operation_type = 0
             AND so.product_id = i.product_id AND so.shop_id = r.shop_id AND so.warehouse_type_id = i.warehouse_type_id
             AND so.quantity = i.quantity AND so.operation_date BETWEEN v_created_at AND p_period_end;
        SET v_difference = v_line_diff + ABS(v_header - v_lines) + IF(v_payment IS NULL, 0, ABS(v_payment - v_lines));
        SET v_reason = CASE
            WHEN v_line_count = 0 OR v_lines <= 0 THEN 'В чеке нет корректных позиций'
            WHEN v_payment IS NULL OR v_payment_type <> 1 OR v_paid_at NOT BETWEEN v_created_at AND p_period_end
                THEN 'Не найдена оплата чека в границах периода'
            WHEN v_bad_stock > 0 THEN 'Не совпадает расход по строкам чека'
            WHEN v_difference <> 0 THEN 'Расходятся суммы строк, чека или оплаты'
            ELSE NULL
        END;
        IF v_reason IS NOT NULL THEN
            INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text, details)
            VALUES (v_run_id, v_receipt_id, 'ERROR', 'RECEIPT_REJECTED', v_reason,
                    JSON_OBJECT('calculated_total', v_lines, 'receipt_amount', v_header, 'cash_amount', v_payment,
                                'line_difference', v_line_diff, 'stock_mismatches', v_bad_stock));
            SET p_error_count = p_error_count + 1, p_adjustment_amount = p_adjustment_amount + v_difference;
            ITERATE check_receipts;
        END IF;

        IF v_mode = 'POST' THEN
            UPDATE receipt SET period_close_run_id = v_run_id WHERE receipt_id = v_receipt_id;
        END IF;
        INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
        VALUES (v_run_id, v_receipt_id, 'INFO', IF(v_mode = 'POST', 'RECEIPT_POSTED', 'RECEIPT_CALCULATED'),
                CONCAT('Позиций: ', v_line_count, ', сумма: ', v_lines, ' руб.'));
        SET p_receipt_count = p_receipt_count + 1, p_item_count = p_item_count + v_line_count,
            p_sales_amount = p_sales_amount + v_lines;
    END LOOP;
    CLOSE receipts;

    COMMIT;
    SET v_started = FALSE;
    SELECT v_run_id AS `Код запуска`, v_mode AS `Режим`,
           p_receipt_count AS `Чеков прошло сверку`, p_item_count AS `Позиций прошло сверку`,
           p_sales_amount AS `Сумма продаж, руб.`, p_adjustment_amount AS `Расхождения, руб.`,
           p_error_count AS `Отклонено чеков`, p_warning_count AS `Предупреждений`;
    SELECT receipt_id AS `Код чека`, event_level AS `Уровень события`, event_code AS `Код события`,
           message_text AS `Сообщение`, details AS `Подробности`
    FROM audit_log WHERE run_id = v_run_id ORDER BY event_id;
END//

-- T1. Нормализация артикулов и штрихкодов. Ведущие нули сохраняются.
CREATE TRIGGER trg_product_normalize_bi BEFORE INSERT ON product
FOR EACH ROW
BEGIN
    SET NEW.sku = UPPER(TRIM(NEW.sku));
    SET NEW.barcode = NULLIF(TRIM(NEW.barcode), '');
    IF NEW.sku IS NULL OR NEW.sku = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Укажите артикул товара';
    END IF;
END//

-- T2. Остаток вычисляется из журнала по товару, магазину и виду склада.
-- Блокировка карточки товара сериализует изменения даже при пустом журнале.
CREATE TRIGGER trg_stock_guard_bi BEFORE INSERT ON stock_operation
FOR EACH ROW
BEGIN
    DECLARE v_product INT DEFAULT NULL;
    DECLARE v_available DECIMAL(24,3);
    DECLARE v_last DATETIME;

    IF NEW.operation_type IS NULL OR NEW.operation_type NOT IN (0, 1, 2, 3)
       OR NEW.quantity IS NULL OR NEW.quantity <= 0
       OR NEW.operation_date IS NULL OR NEW.operation_date > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте вид, количество и момент складского движения';
    END IF;
    IF (NEW.operation_type IN (0, 2)) <> (NEW.receipt_item_id IS NOT NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Продажа и возврат требуют ссылки на строку чека';
    END IF;

    IF NEW.receipt_item_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM receipt_item ri JOIN receipt r ON r.receipt_id = ri.receipt_id
        WHERE ri.receipt_item_id = NEW.receipt_item_id AND ri.product_id = NEW.product_id
          AND ri.warehouse_type_id = NEW.warehouse_type_id AND r.shop_id = NEW.shop_id
          AND ri.quantity = NEW.quantity AND r.created_at <= NEW.operation_date
          AND (NEW.operation_type = 0 OR EXISTS (
              SELECT 1 FROM sale_return sr WHERE sr.receipt_id = r.receipt_id
          ))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Движение не соответствует строке чека или возврату';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_product = NULL;
        SELECT product_id INTO v_product FROM product WHERE product_id = NEW.product_id FOR UPDATE;
    END;
    IF v_product IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Номенклатура не найдена';
    END IF;

    -- Блокирующее чтение видит результат уже завершившегося списания другой кассы.
    SELECT COALESCE(SUM(CASE WHEN operation_type IN (1, 2) THEN quantity ELSE -quantity END), 0),
           MAX(operation_date)
    INTO v_available, v_last
    FROM stock_operation
    WHERE product_id = NEW.product_id AND shop_id = NEW.shop_id AND warehouse_type_id = NEW.warehouse_type_id
    LOCK IN SHARE MODE;

    IF NEW.operation_date < v_last THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Движение датировано раньше последней операции этого склада';
    END IF;
    IF NEW.operation_type IN (0, 3) AND NEW.quantity > v_available THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Расход превышает остаток на выбранном складе';
    END IF;
END//

-- T3. Синхронизация согласованной оплаты при изменении учётной суммы чека.
-- Если суммы уже расходились, изменение оплаты не производится: P3 передаст расхождение на сверку.
CREATE TRIGGER trg_receipt_cash_au AFTER UPDATE ON receipt
FOR EACH ROW
BEGIN
    IF NEW.receipt_id <> OLD.receipt_id OR NEW.shop_id <> OLD.shop_id
       OR NEW.employee_id <> OLD.employee_id OR NEW.created_at <> OLD.created_at
       OR NEW.cash_operation_id <> OLD.cash_operation_id OR NEW.bonus_rate <> OLD.bonus_rate THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Реквизиты проведённого чека менять нельзя';
    END IF;

    IF NOT (NEW.period_close_run_id <=> OLD.period_close_run_id) THEN
        IF OLD.period_close_run_id IS NOT NULL OR NOT EXISTS (
            SELECT 1 FROM period_close p
            WHERE p.run_id = NEW.period_close_run_id AND p.mode = 'POST'
              AND OLD.created_at BETWEEN p.period_start AND p.period_end
              AND (p.shop_id IS NULL OR p.shop_id = OLD.shop_id)
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек можно однократно привязать к проведению своего периода';
        END IF;
    END IF;

    IF NEW.total_amount <> OLD.total_amount THEN
        IF EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = OLD.receipt_id) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'По чеку проведён возврат, исправление запрещено';
        END IF;
        IF OLD.period_close_run_id IS NOT NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек зарегистрирован при закрытии периода';
        END IF;
        IF NEW.period_close_run_id IS NOT NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сумму чека нельзя изменять одновременно с закрытием периода';
        END IF;

        UPDATE cash_operation SET amount = NEW.total_amount
        WHERE cash_operation_id = NEW.cash_operation_id AND operation_type = 1 AND amount = OLD.total_amount;
        INSERT INTO audit_log (receipt_id, event_level, event_code, message_text, details)
        VALUES (NEW.receipt_id, 'INFO', IF(ROW_COUNT() = 1, 'CASH_SYNC', 'RECEIPT_AMOUNT_CHANGED'),
                CONCAT('Учётная сумма чека изменена с ', OLD.total_amount, ' до ', NEW.total_amount, ' руб.'),
                JSON_OBJECT('before', OLD.total_amount, 'after', NEW.total_amount));
    END IF;
END//

DELIMITER ;

-- После загрузки данных можно выполнить эти три запроса отдельно:
-- Q1 SELECT * FROM client_card_contacts WHERE `Номер бонусной карты` = '0099000001' ORDER BY `ФИО клиента`, `Электронная почта`;
-- Q2 SELECT * FROM shop_sales_summary ORDER BY `Выручка, руб.` DESC, `Код магазина`;
-- Q3 SELECT * FROM product_sales_summary ORDER BY `Выручка, руб.` DESC, `Артикул`;
