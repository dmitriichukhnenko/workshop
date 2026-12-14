SET NAMES utf8mb4;
USE IST04_Project;

-- Q1. Контакты клиента. Несколько телефонов и адресов остаются в одной строке.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW client_card_contacts AS
SELECT TRIM(CONCAT(c.surname, ' ', c.first_name, ' ', IFNULL(c.patronymic, ''))) AS `ФИО Клиента`,
       c.bonus_card_number AS `Бонусная карта`,
       DATE_FORMAT(c.birth_date, '%d.%m.%Y') AS `Дата рождения`,
       CASE c.gender WHEN 1 THEN 'Мужской' WHEN 2 THEN 'Женский' ELSE 'Не указан' END AS `Пол`,
       ct.phones AS `Телефон`, ct.emails AS `Email`
FROM client c
LEFT JOIN (
    SELECT client_id,
           GROUP_CONCAT(DISTINCT phone_number ORDER BY phone_number SEPARATOR ', ') AS phones,
           GROUP_CONCAT(DISTINCT email ORDER BY email SEPARATOR ', ') AS emails
    FROM contact WHERE client_id IS NOT NULL GROUP BY client_id
) ct ON ct.client_id = c.client_id
ORDER BY c.surname, c.first_name, c.patronymic, c.client_id;

-- Q2. По каждому чеку суммируем количество, выручку учитываем один раз. Возвраты исключаем.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW shop_sales_summary AS
WITH sales_by_receipt AS (
    SELECT r.shop_id, r.receipt_id, r.total_amount, SUM(i.quantity) AS units
    FROM receipt r JOIN receipt_item i ON i.receipt_id = r.receipt_id
    LEFT JOIN sale_return sr ON sr.receipt_id = r.receipt_id
    GROUP BY r.shop_id, r.receipt_id, r.total_amount
    HAVING COUNT(sr.receipt_id) = 0
), totals AS (
    SELECT s.shop_id, s.name, COUNT(b.receipt_id) AS checks_sold,
           COALESCE(SUM(b.units), 0) AS units, COALESCE(SUM(b.total_amount), 0) AS revenue
    FROM shop s
    LEFT JOIN sales_by_receipt b ON b.shop_id = s.shop_id
    GROUP BY s.shop_id, s.name
), ranked AS (
    SELECT t.*, SUM(revenue) OVER () AS network_sales, RANK() OVER (ORDER BY revenue DESC) AS place
    FROM totals t
)
SELECT name AS `Магазин`, checks_sold AS `Количество чеков`, units AS `Продано единиц`,
       revenue AS `Выручка магазина`,
       COALESCE(ROUND(revenue / NULLIF(checks_sold, 0), 2), 0.00) AS `Средний чек`,
       network_sales AS `Общая выручка`,
       COALESCE(ROUND(100 * revenue / NULLIF(network_sales, 0), 2), 0.00) AS `Доля в выручке (%)`,
       place AS `Место в рейтинге`,
       CASE WHEN place <= 3 THEN 'Топ-3 лидера' WHEN place <= 10 THEN 'Средний уровень'
            ELSE 'Низкий рейтинг' END AS `Категория магазина`
FROM ranked ORDER BY revenue DESC, shop_id;

-- Q3. Продажи, остатки и поставщиков считаем отдельно, чтобы связи не умножали суммы.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW product_sales_summary AS
WITH sales AS (
    SELECT i.product_id, SUM(i.quantity) AS units, SUM(i.total_amount) AS revenue,
           COUNT(DISTINCT i.receipt_id) AS receipts
    FROM receipt_item i
    WHERE NOT EXISTS (SELECT 1 FROM sale_return sr WHERE sr.receipt_id = i.receipt_id)
    GROUP BY i.product_id
), vendors AS (
    SELECT sp.product_id, COUNT(*) AS suppliers,
           GROUP_CONCAT(s.legal_name ORDER BY s.legal_name, s.supplier_id SEPARATOR ', ') AS names_list
    FROM supplier_product sp JOIN supplier s ON s.supplier_id = sp.supplier_id
    GROUP BY sp.product_id
), balances AS (
    SELECT product_id, SUM(IF(operation_type IN (1, 2), quantity, -quantity)) AS balance
    FROM stock_operation GROUP BY product_id
)
SELECT p.name AS `Наименование товара`, p.sku AS `Артикул`, p.barcode AS `Штрих-код`,
       (SELECT pp.price FROM product_price pp
        WHERE pp.product_id = p.product_id AND pp.price_date <= NOW()
        ORDER BY pp.price_date DESC LIMIT 1) AS `Текущая цена`,
       COALESCE(v.suppliers, 0) AS `Кол-во поставщиков`,
       COALESCE(v.names_list, 'Не указаны') AS `Список поставщиков`,
       COALESCE(b.balance, 0) AS `Остаток на складе`, COALESCE(s.units, 0) AS `Продано единиц`,
       COALESCE(s.revenue, 0) AS `Общая выручка`, COALESCE(s.receipts, 0) AS `Кол-во чеков`,
       RANK() OVER (ORDER BY COALESCE(s.revenue, 0) DESC) AS `Место в рейтинге`,
       CASE WHEN s.units > 10 THEN 'Высокий спрос' WHEN s.units > 5 THEN 'Средний спрос'
            ELSE 'Низкий спрос' END AS `Статус спроса`,
       CASE WHEN COALESCE(b.balance, 0) <= 0 THEN 'Нет в наличии'
            WHEN b.balance <= 5 THEN 'Заканчивается'
            WHEN b.balance >= 50 THEN 'Избыток' ELSE 'В наличии' END AS `Статус наличия`
FROM product p LEFT JOIN sales s ON s.product_id = p.product_id
LEFT JOIN vendors v ON v.product_id = p.product_id
LEFT JOIN balances b ON b.product_id = p.product_id
ORDER BY COALESCE(s.revenue, 0) DESC, p.name, p.product_id;

DELIMITER //

-- P1. Штат на дату. День увольнения входит в период работы, флаг 0 показывает всех.
CREATE OR REPLACE PROCEDURE sp_get_staff_roster(
    IN p_as_of_date DATE, IN p_job_position_id INT, IN p_active_only TINYINT,
    OUT p_employee_count INT, OUT p_total_payroll DECIMAL(12,2)
)
READS SQL DATA
BEGIN
    DECLARE v_day DATE DEFAULT COALESCE(p_as_of_date, CURDATE());
    DECLARE v_active TINYINT DEFAULT COALESCE(p_active_only, 1);
    IF v_day > CURDATE() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Дата расписания не может быть в будущем';
    END IF;
    IF v_active NOT IN (0, 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Допустимы только 0, 1 или NULL';
    END IF;
    IF p_job_position_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM job_position WHERE job_position_id = p_job_position_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Указанная должность не найдена';
    END IF;

    SELECT COUNT(*), COALESCE(SUM(j.salary), 0.00) INTO p_employee_count, p_total_payroll
    FROM employee e JOIN job_position j ON j.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR j.job_position_id = p_job_position_id)
      AND (v_active = 0 OR (e.employment_date <= v_day
                           AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_day)));

    SELECT e.employee_id AS `Код сотрудника`,
           CONCAT_WS(' ', e.surname, e.first_name, e.patronymic) AS `ФИО`,
           j.name AS `Должность`, j.salary AS `Оклад`,
           CASE e.gender WHEN 1 THEN 'Мужской' WHEN 2 THEN 'Женский' ELSE 'Не указан' END AS `Пол`,
           e.employment_date AS `Дата приёма`, e.dismissal_date AS `Дата увольнения`,
           GREATEST(0, TIMESTAMPDIFF(YEAR, e.employment_date,
               LEAST(v_day, COALESCE(e.dismissal_date, v_day)))) AS `Стаж (полных лет)`,
           CASE WHEN e.employment_date > v_day THEN 'Ещё не принят'
                WHEN e.dismissal_date < v_day THEN 'Уволен' ELSE 'Работает' END AS `Статус на дату`
    FROM employee e JOIN job_position j ON j.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR j.job_position_id = p_job_position_id)
      AND (v_active = 0 OR (e.employment_date <= v_day
                           AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_day)))
    ORDER BY j.name, e.surname, e.first_name, e.employee_id;
END//

-- P2. Продажа одной позиции. Остаток считаем по магазину, списание относим к выбранному складу.
-- Без карты покупателя бонусы не начисляются.
CREATE OR REPLACE PROCEDURE sp_create_sale(
    IN p_shop_id INT, IN p_employee_id INT, IN p_product_id INT, IN p_warehouse_type_id INT,
    IN p_quantity DECIMAL(12,3), IN p_client_id INT, IN p_sold_at DATETIME,
    IN p_bonus_rate DECIMAL(5,2),
    OUT p_receipt_id INT, OUT p_total_amount DECIMAL(12,2),
    OUT p_stock_after DECIMAL(12,3), OUT p_bonus_earned DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_moment DATETIME DEFAULT COALESCE(p_sold_at, NOW());
    DECLARE v_rate DECIMAL(5,2) DEFAULT COALESCE(p_bonus_rate, 0);
    DECLARE v_card VARCHAR(32);
    DECLARE v_hire, v_leave DATE;
    DECLARE v_price, v_total, v_bonus DECIMAL(12,2);
    DECLARE v_stock DECIMAL(18,3);
    DECLARE v_cash_id, v_stock_id, v_receipt_id, v_locked INT;
    DECLARE v_tx, v_day_only BOOLEAN DEFAULT FALSE;
    DECLARE v_missing VARCHAR(128);
    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_missing;
    END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        RESIGNAL;
    END;

    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Количество должно быть положительным';
    END IF;
    IF v_moment > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Момент продажи не может быть в будущем';
    END IF;
    IF v_rate NOT BETWEEN 0 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Процент бонусов должен быть от 0 до 100';
    END IF;
    IF @@in_transaction THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Завершите внешнюю транзакцию перед продажей';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Магазин не найден';
    END IF;
    SET v_missing = 'Сотрудник не найден';
    SELECT employment_date, dismissal_date INTO v_hire, v_leave
    FROM employee WHERE employee_id = p_employee_id;
    IF NOT EXISTS (SELECT 1 FROM product WHERE product_id = p_product_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Номенклатура не найдена';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM warehouse_type WHERE warehouse_type_id = p_warehouse_type_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Вид склада не найден';
    END IF;
    IF v_hire > DATE(v_moment) OR v_leave < DATE(v_moment) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сотрудник не состоял в штате на дату продажи';
    END IF;
    IF p_client_id IS NOT NULL THEN
        SET v_missing = 'Клиент не найден';
        SELECT bonus_card_number INTO v_card FROM client WHERE client_id = p_client_id;
    END IF;
    SET v_missing = 'На момент продажи цена не установлена';
    SELECT price INTO v_price FROM product_price
    WHERE product_id = p_product_id AND price_date <= v_moment
    ORDER BY price_date DESC LIMIT 1;
    IF v_price <= 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_missing; END IF;
    SELECT COALESCE(SUM(IF(operation_type IN (1, 2), quantity, -quantity)), 0) INTO v_stock
    FROM stock_operation WHERE shop_id = p_shop_id AND product_id = p_product_id;
    IF v_stock < p_quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Недостаточный остаток в магазине';
    END IF;
    SELECT COUNT(*) > 0 INTO v_day_only FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'stock_operation'
      AND COLUMN_NAME = 'operation_date' AND DATA_TYPE = 'tinyint';

    START TRANSACTION;
    SET v_tx = TRUE;
    -- Кассы, продающие один товар, повторяют проверку после захвата блокировки.
    SET v_missing = 'Номенклатура не найдена';
    SELECT product_id INTO v_locked FROM product WHERE product_id = p_product_id FOR UPDATE;
    SET v_missing = 'Сотрудник не состоял в штате на дату продажи';
    SELECT employee_id INTO v_locked FROM employee
    WHERE employee_id = p_employee_id AND employment_date <= DATE(v_moment)
      AND (dismissal_date IS NULL OR dismissal_date >= DATE(v_moment)) LOCK IN SHARE MODE;
    IF p_client_id IS NOT NULL THEN
        SET v_missing = 'Клиент не найден';
        SELECT bonus_card_number INTO v_card FROM client WHERE client_id = p_client_id LOCK IN SHARE MODE;
    END IF;
    SET v_missing = 'На момент продажи цена не установлена';
    SELECT price INTO v_price FROM product_price
    WHERE product_id = p_product_id AND price_date <= v_moment AND price > 0
    ORDER BY price_date DESC LIMIT 1 LOCK IN SHARE MODE;
    SELECT COALESCE(SUM(IF(operation_type IN (1, 2), quantity, -quantity)), 0) INTO v_stock
    FROM stock_operation WHERE shop_id = p_shop_id AND product_id = p_product_id FOR UPDATE;
    IF v_stock < p_quantity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Недостаточный остаток в магазине';
    END IF;
    SET v_total = ROUND(p_quantity * v_price, 2);
    IF v_total <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'После округления сумма продажи должна быть положительной';
    END IF;
    IF v_card IS NULL THEN SET v_rate = 0; END IF;
    SET v_bonus = ROUND(v_total * v_rate / 100, 2);

    INSERT INTO cash_operation(operation_type, amount, basis, operation_date)
    VALUES (1, v_total, 'Оплата покупки', v_moment);
    SET v_cash_id = LAST_INSERT_ID();

    INSERT INTO stock_operation(product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
    VALUES (p_product_id, p_shop_id, p_warehouse_type_id, 0, p_quantity,
            IF(v_day_only, DAY(v_moment), v_moment));
    SET v_stock_id = LAST_INSERT_ID();

    INSERT INTO receipt(employee_id, cash_operation_id, stock_operation_id, shop_id, client_id, created_at, bonus_rate)
    VALUES (p_employee_id, v_cash_id, v_stock_id, p_shop_id, p_client_id, v_moment, v_rate);
    SET v_receipt_id = LAST_INSERT_ID();

    INSERT INTO receipt_item(receipt_id, product_id, stock_operation_id, quantity)
    VALUES (v_receipt_id, p_product_id, v_stock_id, p_quantity);
    UPDATE receipt SET receipt_id = receipt_id WHERE receipt_id = v_receipt_id;
    IF NOT EXISTS (SELECT 1 FROM receipt WHERE receipt_id = v_receipt_id AND total_amount = v_total) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Не совпадают сумма чека и оплата';
    END IF;
    IF v_bonus > 0 THEN
        INSERT INTO bonus_operation(client_id, receipt_id, operation_type, amount, operation_date)
        VALUES (p_client_id, v_receipt_id, 1, v_bonus, v_moment);
    END IF;

    SET p_receipt_id = v_receipt_id, p_total_amount = v_total,
        p_stock_after = v_stock - p_quantity, p_bonus_earned = v_bonus;
    COMMIT;
    SET v_tx = FALSE;
END//

-- P3. Сверка продаж за период. Фильтр поставщика включает чек целиком.
-- RASCET сохраняет журнал. PROVEDENIE исправляет суммы и заполняет реестр.
CREATE OR REPLACE PROCEDURE sp_close_period(
    IN p_period_start DATETIME, IN p_period_end DATETIME,
    IN p_shop_id INT, IN p_region_id INT, IN p_supplier_id INT, IN p_mode VARCHAR(12),
    OUT p_receipt_count INT, OUT p_item_count INT, OUT p_sales_amount DECIMAL(12,2),
    OUT p_adjustment_amount DECIMAL(12,2), OUT p_error_count INT, OUT p_warning_count INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_mode VARCHAR(12) DEFAULT COALESCE(p_mode, 'RASCET');
    DECLARE v_run CHAR(36) CHARACTER SET ascii DEFAULT UUID();
    DECLARE v_date_type VARCHAR(32);
    DECLARE v_lock VARCHAR(64) DEFAULT CONCAT('close.', MD5(DATABASE()));
    DECLARE v_held, v_prepared, v_tx, v_done, v_day_only BOOLEAN DEFAULT FALSE;
    DECLARE v_receipt, v_employee, v_shop, v_stock, v_cash, v_client INT;
    DECLARE v_at DATETIME;
    DECLARE v_original, v_paid, v_total, v_balance, v_preview DECIMAL(12,2);
    DECLARE v_count, v_unpriced, v_usage INT;
    DECLARE v_stock_ok BOOLEAN;
    DECLARE v_error TEXT;
    DECLARE v_code VARCHAR(48);
    DECLARE receipts CURSOR FOR
        SELECT receipt_id FROM tmp_close_scope ORDER BY created_at, receipt_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        IF v_prepared THEN DEALLOCATE PREPARE close_selection; END IF;
        IF v_held THEN
            DROP TEMPORARY TABLE IF EXISTS tmp_close_scope, tmp_close_prices, tmp_close_lines,
                tmp_close_bonus, tmp_close_stock;
            DO RELEASE_LOCK(v_lock);
        END IF;
        RESIGNAL;
    END;

    IF p_period_start IS NULL OR p_period_end IS NULL
       OR p_period_start > p_period_end OR p_period_end > NOW()
       OR p_period_end > DATE_ADD(p_period_start, INTERVAL 366 DAY) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Недопустимые границы отчётного периода';
    END IF;
    IF BINARY v_mode NOT IN ('RASCET', 'PROVEDENIE') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Режим должен быть RASCET или PROVEDENIE';
    END IF;
    IF @@in_transaction THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Завершите внешнюю транзакцию перед закрытием';
    END IF;
    IF p_shop_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Магазин не найден';
    END IF;
    IF p_region_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM region WHERE region_id = p_region_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Регион не найден';
    END IF;
    IF p_supplier_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier WHERE supplier_id = p_supplier_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Поставщик не найден';
    END IF;

    -- Два перекрывающихся проведения не должны рассчитывать один дефицит параллельно.
    SET v_held = GET_LOCK(v_lock, 10);
    IF COALESCE(v_held, 0) <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Другая сверка ещё не завершена';
    END IF;
    -- Создание таблиц до транзакции исключает неявную фиксацию учётных изменений.
    CREATE TABLE IF NOT EXISTS period_close (
        run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
        period_start DATETIME NOT NULL,
        period_end DATETIME NOT NULL,
        shop_id INT DEFAULT NULL,
        region_id INT DEFAULT NULL,
        supplier_id INT DEFAULT NULL,
        mode VARCHAR(12) NOT NULL,
        closed_at DATETIME NOT NULL,
        PRIMARY KEY (run_id),
        CONSTRAINT chk_close_period CHECK (period_start <= period_end AND period_end <= closed_at),
        CONSTRAINT chk_close_mode CHECK (mode IN ('RASCET', 'PROVEDENIE')),
        CONSTRAINT fk_period_shop FOREIGN KEY (shop_id) REFERENCES shop (shop_id),
        CONSTRAINT fk_period_region FOREIGN KEY (region_id) REFERENCES region (region_id),
        CONSTRAINT fk_period_supplier FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id)
    ) ENGINE=InnoDB COMMENT='Параметры запуска сверки';

    CREATE TABLE IF NOT EXISTS audit_log (
        event_id BIGINT NOT NULL AUTO_INCREMENT,
        run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
        event_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
        receipt_id INT DEFAULT NULL,
        event_level VARCHAR(16) NOT NULL,
        event_code VARCHAR(48) NOT NULL,
        message_text TEXT NOT NULL,
        PRIMARY KEY (event_id),
        KEY ix_log_run_event (run_id, event_id),
        CONSTRAINT chk_log_level CHECK (event_level IN ('INFO', 'WARN', 'ERROR')),
        CONSTRAINT fk_log_run FOREIGN KEY (run_id) REFERENCES period_close (run_id),
        CONSTRAINT fk_log_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id)
    ) ENGINE=InnoDB COMMENT='Журнал проверок и исправлений';

    CREATE TABLE IF NOT EXISTS Reestr_Prodaj_Magazinov (
        receipt_item_id INT NOT NULL,
        product_id INT NOT NULL,
        run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
        receipt_id INT NOT NULL,
        shop_id INT NOT NULL,
        quantity DECIMAL(12,3) NOT NULL,
        historical_price DECIMAL(12,2) NOT NULL,
        original_line DECIMAL(12,2) NOT NULL,
        calculated_line DECIMAL(12,2) NOT NULL,
        original_receipt DECIMAL(12,2) NOT NULL,
        original_cash DECIMAL(12,2) NOT NULL,
        line_delta DECIMAL(12,2) NOT NULL,
        receipt_delta DECIMAL(12,2) NOT NULL,
        cash_delta DECIMAL(12,2) DEFAULT NULL,
        stock_ok TINYINT NOT NULL,
        PRIMARY KEY (receipt_item_id, product_id),
        KEY ix_register_run (run_id, receipt_id),
        CONSTRAINT chk_register_stock CHECK (stock_ok IN (0, 1)),
        CONSTRAINT fk_register_line FOREIGN KEY (receipt_item_id, product_id) REFERENCES receipt_item (receipt_item_id, product_id),
        CONSTRAINT fk_register_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id),
        CONSTRAINT fk_register_shop FOREIGN KEY (shop_id) REFERENCES shop (shop_id),
        CONSTRAINT fk_register_run FOREIGN KEY (run_id) REFERENCES period_close (run_id)
    ) ENGINE=InnoDB COMMENT='Проведённые позиции и отклонения';

    SELECT MAX(DATA_TYPE) INTO v_date_type FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'stock_operation' AND COLUMN_NAME = 'operation_date';
    SET v_day_only = v_date_type = 'tinyint';
    IF v_date_type IS NULL OR v_date_type NOT IN ('tinyint', 'datetime', 'timestamp', 'date') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Неизвестный тип даты складской операции';
    END IF;

    CREATE TEMPORARY TABLE tmp_close_scope (
        receipt_id INT PRIMARY KEY, created_at DATETIME NOT NULL
    ) ENGINE=InnoDB;
    CREATE TEMPORARY TABLE tmp_close_prices (
        receipt_item_id INT NOT NULL, product_id INT NOT NULL, receipt_id INT NOT NULL,
        quantity DECIMAL(12,3) NOT NULL, original_line DECIMAL(12,2) NOT NULL,
        historical_price DECIMAL(12,2), PRIMARY KEY (receipt_item_id, product_id), KEY (receipt_id)
    ) ENGINE=InnoDB;
    CREATE TEMPORARY TABLE tmp_close_lines LIKE Reestr_Prodaj_Magazinov;
    CREATE TEMPORARY TABLE tmp_close_bonus (
        client_id INT PRIMARY KEY, amount DECIMAL(12,2) NOT NULL
    ) ENGINE=InnoDB;
    CREATE TEMPORARY TABLE tmp_close_stock (
        shop_id INT NOT NULL, product_id INT NOT NULL, warehouse_type_id INT,
        shortage DECIMAL(12,3) NOT NULL, PRIMARY KEY (shop_id, product_id)
    ) ENGINE=InnoDB;

    SET @close_query = 'INSERT INTO tmp_close_scope(receipt_id, created_at)
        SELECT r.receipt_id, r.created_at FROM receipt r WHERE r.created_at BETWEEN ? AND ?';
    IF p_shop_id IS NOT NULL THEN
        SET @close_query = CONCAT(@close_query, ' AND r.shop_id = ', p_shop_id);
    END IF;
    IF p_region_id IS NOT NULL THEN
        SET @close_query = CONCAT(@close_query, ' AND EXISTS (
            SELECT 1 FROM shop s JOIN apartment a ON a.apartment_id = s.apartment_id
            JOIN house h ON h.house_id = a.house_id JOIN street st ON st.street_id = h.street_id
            JOIN settlement n ON n.settlement_id = st.settlement_id
            WHERE s.shop_id = r.shop_id AND n.region_id = ', p_region_id, ')');
    END IF;
    IF p_supplier_id IS NOT NULL THEN
        SET @close_query = CONCAT(@close_query, ' AND EXISTS (
            SELECT 1 FROM receipt_item i JOIN supplier_product sp ON sp.product_id = i.product_id
            WHERE i.receipt_id = r.receipt_id AND sp.supplier_id = ', p_supplier_id, ')');
    END IF;
    SET @close_from = p_period_start, @close_until = p_period_end;
    PREPARE close_selection FROM @close_query;
    SET v_prepared = TRUE;

    START TRANSACTION;
    SET v_tx = TRUE;
    INSERT INTO period_close(run_id, period_start, period_end, shop_id, region_id, supplier_id, mode, closed_at)
    VALUES (v_run, p_period_start, p_period_end, p_shop_id, p_region_id, p_supplier_id, v_mode, NOW());
    INSERT INTO audit_log(run_id, event_level, event_code, message_text)
    VALUES (v_run, IF(v_day_only, 'WARN', 'INFO'), 'STOCK_DATE',
            CONCAT('stock_operation.operation_date = ', v_date_type,
            IF(v_day_only, '. Известен только день месяца. Списание сверяется по всему журналу.',
                           '. Списание сверяется в границах периода.')));
    EXECUTE close_selection USING @close_from, @close_until;
    DEALLOCATE PREPARE close_selection;
    SET v_prepared = FALSE;

    OPEN receipts;
    by_receipt: LOOP
        FETCH receipts INTO v_receipt;
        IF v_done THEN LEAVE by_receipt; END IF;
        SAVEPOINT one_receipt;
        SET v_code = 'SQL_ERROR';
        check_one: BEGIN
            DECLARE EXIT HANDLER FOR SQLEXCEPTION
            BEGIN
                GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
                -- Взаимоблокировка может отменить всю транзакцию InnoDB.
                IF NOT @@in_transaction THEN RESIGNAL; END IF;
                ROLLBACK TO SAVEPOINT one_receipt;
                INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run, v_receipt, 'ERROR', v_code, v_error);
            END;

            SELECT MAX(employee_id), MAX(shop_id), MAX(client_id), MAX(created_at),
                   MAX(cash_operation_id), MAX(stock_operation_id), MAX(total_amount)
            INTO v_employee, v_shop, v_client, v_at, v_cash, v_stock, v_original
            FROM receipt WHERE receipt_id = v_receipt FOR UPDATE;
            SELECT COUNT(*) INTO v_count FROM receipt_item WHERE receipt_id = v_receipt FOR UPDATE;
            IF v_count = 0 THEN
                INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run, v_receipt, 'WARN', 'EMPTY_RECEIPT', 'Чек не содержит позиций');
                LEAVE check_one;
            END IF;
            IF EXISTS (
                SELECT 1 FROM receipt_item i JOIN Reestr_Prodaj_Magazinov reg
                ON reg.receipt_item_id = i.receipt_item_id AND reg.product_id = i.product_id
                WHERE i.receipt_id = v_receipt
            ) OR EXISTS (SELECT 1 FROM Reestr_Prodaj_Magazinov WHERE receipt_id = v_receipt) THEN
                INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run, v_receipt, 'WARN', 'ALREADY_POSTED', 'В реестре уже есть позиции чека. Пропущен весь чек');
                LEAVE check_one;
            END IF;
            IF NOT EXISTS (SELECT 1 FROM employee
                WHERE employee_id = v_employee AND employment_date <= DATE(v_at)
                  AND (dismissal_date IS NULL OR dismissal_date >= DATE(v_at))) THEN
                SET v_code = 'CASHIER';
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Кассир не состоял в штате на дату чека';
            END IF;

            INSERT INTO tmp_close_prices
            SELECT i.receipt_item_id, i.product_id, i.receipt_id, i.quantity, i.total_amount,
                   (SELECT pp.price FROM product_price pp
                    WHERE pp.product_id = i.product_id AND pp.price_date <= v_at
                    ORDER BY pp.price_date DESC LIMIT 1)
            FROM receipt_item i WHERE i.receipt_id = v_receipt;
            SELECT SUM(historical_price IS NULL OR historical_price <= 0),
                   SUM(ROUND(quantity * historical_price, 2)) INTO v_unpriced, v_total
            FROM tmp_close_prices WHERE receipt_id = v_receipt;
            IF v_unpriced > 0 THEN
                SET v_code = 'NO_PRICE';
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Нет положительной цены для одной из строк чека';
            END IF;

            SELECT MAX(amount) INTO v_paid FROM cash_operation WHERE cash_operation_id = v_cash FOR UPDATE;
            SELECT COUNT(*) INTO v_usage FROM receipt WHERE cash_operation_id = v_cash;
            IF v_usage > 1 THEN
                INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run, v_receipt, 'WARN', 'SHARED_CASH', 'Общая оплата нескольких чеков требует ручной сверки');
            END IF;
            SELECT COUNT(*) > 0 INTO v_stock_ok FROM stock_operation so
            WHERE so.stock_operation_id = v_stock AND so.shop_id = v_shop AND so.operation_type = 0
              AND EXISTS (SELECT 1 FROM receipt_item i
                          WHERE i.receipt_id = v_receipt AND i.product_id = so.product_id);
            IF EXISTS (
                SELECT 1 FROM receipt_item i JOIN stock_operation so ON so.stock_operation_id = i.stock_operation_id
                WHERE i.receipt_id = v_receipt
                  AND (so.shop_id <> v_shop OR so.product_id <> i.product_id OR so.operation_type <> 0)
            ) THEN SET v_stock_ok = FALSE; END IF;
            IF NOT v_stock_ok THEN
                INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run, v_receipt, 'WARN', 'STOCK_LINK', 'Магазин, товар или вид движения не соответствует чеку');
            END IF;

            INSERT INTO tmp_close_lines
                (receipt_item_id, product_id, run_id, receipt_id, shop_id, quantity, historical_price,
                 original_line, calculated_line, original_receipt, original_cash, line_delta,
                 receipt_delta, cash_delta, stock_ok)
            SELECT receipt_item_id, product_id, v_run, v_receipt, v_shop, quantity, historical_price,
                   original_line, ROUND(quantity * historical_price, 2), v_original, v_paid,
                   ROUND(quantity * historical_price, 2) - original_line, v_total - v_original,
                   IF(v_usage = 1, v_total - v_paid, NULL), v_stock_ok
            FROM tmp_close_prices WHERE receipt_id = v_receipt;

            IF v_mode = 'PROVEDENIE' THEN
                -- T2 перепроверяет сумму. T3 запускается отдельно от изменения строк.
                UPDATE receipt_item i JOIN tmp_close_lines t
                  ON t.receipt_item_id = i.receipt_item_id AND t.product_id = i.product_id
                SET i.total_amount = t.calculated_line
                WHERE t.receipt_id = v_receipt AND t.line_delta <> 0;
                UPDATE receipt SET receipt_id = receipt_id WHERE receipt_id = v_receipt;
                IF v_usage = 1 AND v_paid <> v_total THEN
                    UPDATE cash_operation SET amount = v_total WHERE cash_operation_id = v_cash;
                END IF;
            END IF;

            IF v_client IS NOT NULL THEN
                SELECT COALESCE(SUM(IF(operation_type = 0, -amount, amount)), 0) INTO v_balance
                FROM bonus_operation WHERE client_id = v_client AND operation_date <= v_at;
                -- В расчёте ранее предложенные пополнения существуют только в этой сессии.
                SELECT COALESCE(SUM(amount), 0) INTO v_preview FROM tmp_close_bonus WHERE client_id = v_client;
                SET v_balance = v_balance + v_preview;
                IF v_balance < 0 THEN
                    INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
                    VALUES (v_run, v_receipt, 'WARN', 'NEGATIVE_BONUS', CONCAT('Дефицит бонусов ', -v_balance));
                    IF v_mode = 'PROVEDENIE' THEN
                        INSERT INTO bonus_operation(client_id, receipt_id, operation_type, amount, operation_date)
                        VALUES (v_client, v_receipt, 3, -v_balance, v_at);
                    ELSE
                        INSERT INTO tmp_close_bonus(client_id, amount) VALUES (v_client, -v_balance)
                        ON DUPLICATE KEY UPDATE amount = amount + VALUES(amount);
                    END IF;
                END IF;
            END IF;
            IF v_mode = 'PROVEDENIE' THEN
                INSERT INTO Reestr_Prodaj_Magazinov
                SELECT * FROM tmp_close_lines WHERE receipt_id = v_receipt;
            END IF;
            INSERT INTO audit_log(run_id, receipt_id, event_level, event_code, message_text)
            VALUES (v_run, v_receipt, 'INFO', IF(v_mode = 'PROVEDENIE', 'POSTED', 'CALCULATED'),
                    CONCAT('Позиций ', v_count, '. Сумма ', v_original, ', расчёт ', v_total,
                           ', касса ', v_paid, IF(v_usage = 1, '', ' (общая)')));
        END check_one;
        RELEASE SAVEPOINT one_receipt;
    END LOOP;
    CLOSE receipts;


    -- Ранее проведённые продажи не должны повторно использовать тот же складской расход.
    INSERT INTO tmp_close_stock(shop_id, product_id, warehouse_type_id, shortage)
    WITH sold AS (
        SELECT shop_id, product_id, SUM(quantity) AS units FROM tmp_close_lines GROUP BY shop_id, product_id
    ), earlier AS (
        SELECT reg.shop_id, reg.product_id, SUM(reg.quantity) AS units
        FROM Reestr_Prodaj_Magazinov reg JOIN receipt r ON r.receipt_id = reg.receipt_id
        WHERE reg.run_id <> v_run AND r.created_at BETWEEN p_period_start AND p_period_end
        GROUP BY reg.shop_id, reg.product_id
    ), expenses AS (
        SELECT shop_id, product_id, SUM(quantity) AS units FROM stock_operation
        WHERE operation_type IN (0, 3)
          AND (v_day_only OR operation_date BETWEEN p_period_start AND p_period_end)
        GROUP BY shop_id, product_id
    ), warehouse_choice AS (
        SELECT shop_id, product_id, warehouse_type_id,
               ROW_NUMBER() OVER (PARTITION BY shop_id, product_id
                                  ORDER BY COUNT(*) DESC, warehouse_type_id) AS priority_no
        FROM stock_operation WHERE operation_type IN (0, 3)
        GROUP BY shop_id, product_id, warehouse_type_id
    )
    SELECT s.shop_id, s.product_id, w.warehouse_type_id,
           s.units + COALESCE(e.units, 0) - COALESCE(x.units, 0)
    FROM sold s LEFT JOIN earlier e USING (shop_id, product_id)
    LEFT JOIN expenses x USING (shop_id, product_id)
    LEFT JOIN warehouse_choice w ON w.shop_id = s.shop_id AND w.product_id = s.product_id AND w.priority_no = 1
    WHERE s.units + COALESCE(e.units, 0) > COALESCE(x.units, 0);

    INSERT INTO audit_log(run_id, event_level, event_code, message_text)
    SELECT v_run, 'WARN', IF(warehouse_type_id IS NULL, 'STOCK_UNRESOLVED', 'STOCK_SHORTAGE'),
           CONCAT('Магазин №', shop_id, ', товар №', product_id, '. Недостаёт списаний на ', shortage,
                  IF(warehouse_type_id IS NULL, '. Нет данных для выбора склада',
                     CONCAT('. Вид склада №', warehouse_type_id)))
    FROM tmp_close_stock ORDER BY shop_id, product_id;
    IF v_mode = 'PROVEDENIE' THEN
        INSERT INTO stock_operation(shop_id, product_id, warehouse_type_id, operation_type, quantity, operation_date)
        SELECT shop_id, product_id, warehouse_type_id, 3, shortage,
               IF(v_day_only, DAY(p_period_end), p_period_end)
        FROM tmp_close_stock WHERE warehouse_type_id IS NOT NULL;
    END IF;

    -- Отклонения итога чека и оплаты учитываем один раз на чек.
    SELECT COUNT(*), COALESCE(SUM(items), 0), COALESCE(SUM(revenue), 0), COALESCE(SUM(adjustments), 0)
    INTO p_receipt_count, p_item_count, p_sales_amount, p_adjustment_amount
    FROM (
        SELECT receipt_id, COUNT(*) AS items, SUM(calculated_line) AS revenue,
               SUM(ABS(line_delta)) + MAX(ABS(receipt_delta)) + COALESCE(MAX(ABS(cash_delta)), 0) AS adjustments
        FROM tmp_close_lines GROUP BY receipt_id
    ) per_check;
    SELECT COUNT(IF(event_level = 'ERROR', 1, NULL)), COUNT(IF(event_level = 'WARN', 1, NULL))
    INTO p_error_count, p_warning_count FROM audit_log WHERE run_id = v_run;
    INSERT INTO audit_log(run_id, event_level, event_code, message_text)
    VALUES (v_run, 'INFO', 'FINISH', CONCAT(v_mode, '. Принято чеков ', p_receipt_count,
            ', отклонено ', p_error_count, ', предупреждений ', p_warning_count));

    -- Построчный реестр на момент проверки, до исправления сумм.
    SELECT t.receipt_id AS `Чек`, t.receipt_item_id AS `Строка`, r.created_at AS `Дата продажи`,
           s.name AS `Магазин`, p.sku AS `Артикул`, p.name AS `Товар`, t.quantity AS `Количество`,
           t.historical_price AS `Цена на дату чека`, t.original_line AS `Учётная сумма строки`,
           t.calculated_line AS `Расчётная сумма строки`, t.line_delta AS `Отклонение`,
           t.original_receipt AS `Исходная сумма чека`, t.original_cash AS `Исходная сумма кассы`
    FROM tmp_close_lines t
    JOIN receipt r ON r.receipt_id = t.receipt_id
    JOIN shop s ON s.shop_id = t.shop_id
    JOIN product p ON p.product_id = t.product_id
    ORDER BY t.receipt_id, t.receipt_item_id, t.product_id;

    -- Доли и ранги магазинов по расчётной выручке.
    WITH stores AS (
        SELECT shop_id, COUNT(DISTINCT receipt_id) AS checks_sold, SUM(calculated_line) AS revenue
        FROM tmp_close_lines GROUP BY shop_id
    )
    SELECT s.name AS `Магазин`,
           CONCAT_WS(', ', rg.name, NULLIF(n.name, rg.name), st.name,
                     CONCAT('д. ', h.number), CONCAT('пом. ', a.number)) AS `Адрес`,
           b.checks_sold AS `Чеков`, b.revenue AS `Выручка`,
           COALESCE(ROUND(100 * b.revenue / NULLIF(SUM(b.revenue) OVER (), 0), 2), 0) AS `Доля, %`,
           RANK() OVER (ORDER BY b.revenue DESC) AS `Ранг`
    FROM stores b JOIN shop s ON s.shop_id = b.shop_id
    JOIN apartment a ON a.apartment_id = s.apartment_id JOIN house h ON h.house_id = a.house_id
    JOIN street st ON st.street_id = h.street_id JOIN settlement n ON n.settlement_id = st.settlement_id
    JOIN region rg ON rg.region_id = n.region_id
    ORDER BY b.revenue DESC, s.shop_id;

    -- ABC-класс определяет накопленная доля до добавления товара.
    WITH by_product AS (
        SELECT product_id, SUM(calculated_line) AS revenue FROM tmp_close_lines GROUP BY product_id
    ), abc AS (
        SELECT product_id, revenue, SUM(revenue) OVER () AS total,
               SUM(revenue) OVER (ORDER BY revenue DESC, product_id ROWS UNBOUNDED PRECEDING) AS running,
               RANK() OVER (ORDER BY revenue DESC) AS place
        FROM by_product
    )
    SELECT p.name AS `Товар`, abc.revenue AS `Выручка`,
           COALESCE(ROUND(100 * abc.revenue / NULLIF(abc.total, 0), 2), 0) AS `Доля, %`,
           COALESCE(ROUND(100 * abc.running / NULLIF(abc.total, 0), 2), 0) AS `Накопленная доля, %`,
           CASE WHEN (abc.running - abc.revenue) * 100 < abc.total * 80 THEN 'A'
                WHEN (abc.running - abc.revenue) * 100 < abc.total * 95 THEN 'B' ELSE 'C' END AS `Класс ABC`,
           abc.place AS `Ранг`
    FROM abc JOIN product p ON p.product_id = abc.product_id ORDER BY abc.revenue DESC, abc.product_id;

    -- Журнал текущего запуска.
    SELECT event_id AS `№`, event_time AS `Время`, receipt_id AS `Чек`,
           event_level AS `Уровень`, event_code AS `Код`, message_text AS `Сообщение`
    FROM audit_log WHERE run_id = v_run ORDER BY event_id;

    COMMIT;
    SET v_tx = FALSE;
    DROP TEMPORARY TABLE tmp_close_scope, tmp_close_prices, tmp_close_lines, tmp_close_bonus, tmp_close_stock;
    DO RELEASE_LOCK(v_lock);
    SET v_held = FALSE;
END//

-- T1. Название должности не может быть пустым, оклад должен быть положительным.
CREATE OR REPLACE TRIGGER trg_job_position_normalize_bi BEFORE INSERT ON job_position
FOR EACH ROW
BEGIN
    SET NEW.name = TRIM(NEW.name);
    IF NEW.name IS NULL OR NEW.name = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Укажите наименование должности';
    END IF;
    IF NEW.salary IS NULL OR NEW.salary <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Оклад должен быть положительным';
    END IF;
END//

-- T2. При вставке и изменении позиции действует цена на момент чека.
CREATE OR REPLACE TRIGGER trg_receipt_item_price_bi BEFORE INSERT ON receipt_item
FOR EACH ROW
BEGIN
    DECLARE v_moment DATETIME;
    DECLARE v_price DECIMAL(12,2);

    IF NEW.quantity IS NULL OR NEW.quantity <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Количество должно быть положительным';
    END IF;
    SET v_moment = (SELECT created_at FROM receipt WHERE receipt_id = NEW.receipt_id);
    IF v_moment IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек не найден';
    END IF;
    SET v_price = (
        SELECT price FROM product_price
        WHERE product_id = NEW.product_id AND price_date <= v_moment
        ORDER BY price_date DESC LIMIT 1
    );
    IF v_price IS NULL OR v_price <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'На момент продажи цена не установлена';
    END IF;
    SET NEW.total_amount = ROUND(NEW.quantity * v_price, 2);
END//

CREATE OR REPLACE TRIGGER trg_receipt_item_price_bu BEFORE UPDATE ON receipt_item
FOR EACH ROW
BEGIN
    DECLARE v_moment DATETIME;
    DECLARE v_price DECIMAL(12,2);

    IF NEW.quantity IS NULL OR NEW.quantity <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Количество должно быть положительным';
    END IF;
    SET v_moment = (SELECT created_at FROM receipt WHERE receipt_id = NEW.receipt_id);
    IF v_moment IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек не найден';
    END IF;
    SET v_price = (
        SELECT price FROM product_price
        WHERE product_id = NEW.product_id AND price_date <= v_moment
        ORDER BY price_date DESC LIMIT 1
    );
    IF v_price IS NULL OR v_price <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'На момент продажи цена не установлена';
    END IF;
    SET NEW.total_amount = ROUND(NEW.quantity * v_price, 2);
END//

-- T3. После изменения позиций отдельно обновляем чек в той же транзакции.
CREATE OR REPLACE TRIGGER trg_receipt_total_bu BEFORE UPDATE ON receipt
FOR EACH ROW
BEGIN
    SET NEW.total_amount = (SELECT COALESCE(SUM(i.total_amount), 0.00)
                            FROM receipt_item i WHERE i.receipt_id = OLD.receipt_id);
END//

DELIMITER ;
