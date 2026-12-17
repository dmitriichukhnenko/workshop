SET NAMES utf8mb4;
USE IST04_Project;

-- Результаты проверок сохраняются при откате пробных изменений.
DROP TEMPORARY TABLE IF EXISTS test_results;
CREATE TEMPORARY TABLE test_results (
    code CHAR(4) PRIMARY KEY, ok BOOLEAN, expected VARCHAR(150)
) ENGINE=MEMORY;

-- Q1. Поиск клиента по карте.
INSERT INTO test_results VALUES
('Q1.1', (SELECT COUNT(*) = 1 AND MIN(`ФИО Клиента`) = 'Летунова Кристина'
           AND MIN(Email) = 'client1@wine-retail.invalid'
         FROM client_card_contacts WHERE `Бонусная карта` = 'BONUS000001'), 'Карта BONUS000001 принадлежит Летуновой Кристине'),
('Q1.2', NOT EXISTS (SELECT 1 FROM client_card_contacts WHERE `Бонусная карта` = 'BONUS999999'), 'Неизвестная карта не даёт строк'),
('Q1.3', EXISTS (SELECT 1 FROM client_card_contacts WHERE `ФИО Клиента`='Мартынова Вероника'
         AND `Бонусная карта` IS NULL AND Телефон IS NULL AND Email IS NULL),
         'Клиент без карты и контактов остаётся в списке');

-- Q2. При равной выручке два магазина делят место, следующее пропускается.
INSERT INTO test_results VALUES
('Q2.1', (SELECT COUNT(*) = 2 AND MIN(`Выручка магазина`) = 2098 AND MAX(`Выручка магазина`) = 2098
         FROM shop_sales_summary WHERE `Место в рейтинге` = 48), 'На 48-м месте две точки с выручкой по 2 098 ₽'),
('Q2.2', (SELECT SUM(`Место в рейтинге`=49)=0 AND SUM(`Место в рейтинге`=50
           AND `Выручка магазина`=0 AND `Средний чек`=0
           AND Адрес='Краснодарский край, Краснодар, Улица Виноградных Террас, д. 54, пом. 1Н')=1
         FROM shop_sales_summary),
         '№ 50 без продаж занимает 50-е место, адрес в Краснодаре сохранён'),
('Q2.3', (SELECT COUNT(*)=50 AND COUNT(DISTINCT Адрес)=50 AND COUNT(DISTINCT `Категория магазина`)=3
           AND SUM(`Количество чеков`)=1424 AND SUM(`Выручка магазина`)=2628541
         FROM shop_sales_summary), '50 адресов, после возвратов 1 424 покупки на 2 628 541 ₽');

-- Q3. Два поставщика одного товара не должны удваивать продажи.
INSERT INTO test_results VALUES
('Q3.1', (SELECT `Кол-во поставщиков`=2 AND `Продано единиц`=6 AND `Общая выручка`=6594
           AND `Кол-во чеков`=2 AND `Текущая цена`=1099 AND `Остаток на складе`=5
           AND `Статус спроса`='Средний спрос' AND `Статус наличия`='Заканчивается'
         FROM product_sales_summary WHERE Артикул = 'ALC-0042'), 'ALC-0042 — средний спрос, продано 6 шт. на 6 594 ₽, осталось 5 шт.'),
('Q3.2', NOT EXISTS (SELECT 1 FROM product_sales_summary WHERE Артикул = 'NO-SUCH-SKU'), 'Неизвестный артикул не даёт строк'),
('Q3.3', (SELECT `Остаток на складе`=10 AND `Статус наличия`='В наличии' AND `Кол-во чеков`=0
           AND `Общая выручка`=0 FROM product_sales_summary WHERE Артикул='ALC-0044'),
         'Товар без продаж виден с остатком 10 шт. и нулевой выручкой');

-- T1–T3. Проверка должности, исторической цены и суммы чека.
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    IF @@in_transaction THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Перед автотестами завершите открытую транзакцию';
    END IF;
    START TRANSACTION;
    INSERT INTO job_position(name,salary) VALUES ('  Старший кассир  ',75000);
    INSERT INTO test_results VALUES ('T1.1', (SELECT BINARY name = BINARY 'Старший кассир'
        FROM job_position WHERE job_position_id = LAST_INSERT_ID()), 'Пробелы по краям названия удалены');
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        INSERT INTO job_position(name,salary) VALUES ('   ',75000);
    END;
    INSERT INTO test_results VALUES ('T1.2', msg = 'Укажите наименование должности', 'Пустое название отклонено');

    SET msg = '';
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        INSERT INTO job_position(name,salary) VALUES ('Контролёр',0);
    END;
    INSERT INTO test_results VALUES ('T1.3', msg = 'Оклад должен быть положительным', 'Должность без оклада отклонена');

    UPDATE receipt_item SET quantity=2, total_amount=1 WHERE receipt_item_id=2 AND product_id=1;
    INSERT INTO test_results VALUES ('T2.1', (SELECT total_amount = 1498 FROM receipt_item
        WHERE receipt_item_id=2 AND product_id=1), 'Цена на дату чека даёт 2 × 749 = 1 498 ₽');
    SET msg = '';
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        INSERT INTO receipt_item(receipt_id,product_id,quantity) VALUES (2,1,0);
    END;
    INSERT INTO test_results VALUES ('T2.2', msg = 'Количество должно быть положительным', 'Нулевое количество отклонено');

    UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=2;
    INSERT INTO test_results VALUES ('T3.1', (SELECT total_amount=1592 FROM receipt WHERE receipt_id=2),
        'Итог чека № 2 равен 1 498 + 94 = 1 592 ₽');
    UPDATE receipt SET total_amount=1 WHERE receipt_id=1;
    INSERT INTO test_results VALUES ('T3.2', (SELECT total_amount=799 FROM receipt WHERE receipt_id=1),
        'Вместо 1 ₽ в чеке № 1 осталось 799 ₽');

    -- Для проверки пустого чека не затрагиваем строки уже проведённых продаж.
    INSERT INTO stock_operation(product_id,shop_id,warehouse_type_id,operation_type,quantity,operation_date)
    VALUES (1,1,1,0,2,'2026-10-02 15:01:00');
    SET @movement=LAST_INSERT_ID();
    INSERT INTO receipt(employee_id,cash_operation_id,stock_operation_id,shop_id,created_at)
    SELECT employee_id,cash_operation_id,@movement,shop_id,created_at FROM receipt WHERE receipt_id=1;
    SET @trial=LAST_INSERT_ID();
    INSERT INTO receipt_item(receipt_id,product_id,stock_operation_id,quantity,total_amount)
    VALUES (@trial,1,@movement,2,1);
    UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=@trial;
    INSERT INTO test_results VALUES ('T2.3', (SELECT total_amount=1598 FROM receipt_item
        WHERE receipt_id=@trial), 'При вставке в октябре две единицы стоят 2 × 799 = 1 598 ₽');

    DELETE FROM receipt_item WHERE receipt_id=@trial;
    UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=@trial;
    INSERT INTO test_results VALUES ('T3.3', (SELECT total_amount=0 FROM receipt WHERE receipt_id=@trial),
        'После удаления всех позиций итог чека равен нулю');
    ROLLBACK;
END//

-- P1. Список действующих кассиров на дату и ошибка в параметре отбора.
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    CALL sp_get_staff_roster('2026-11-01',1,1,@n,@fund);
    INSERT INTO test_results VALUES ('P1.1', @n=50 AND @fund=3250000, 'На 1 ноября работают 50 кассиров, фонд 3 250 000 ₽');
    CALL sp_get_staff_roster('2026-05-31',1,1,@n,@fund);
    INSERT INTO test_results VALUES ('P1.2', @n=51 AND @fund=3315000, 'Кассир № 51 входит в штат в день увольнения');
    CALL sp_get_staff_roster('2026-06-01',NULL,0,@n,@fund);
    INSERT INTO test_results VALUES ('P1.3', @n=60 AND @fund=4017000, 'Без отбора по статусу учтены все 60 сотрудников');
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        CALL sp_get_staff_roster(NULL,NULL,5,@n,@fund);
    END;
    INSERT INTO test_results VALUES ('P1.4', msg = 'Допустимы только 0, 1 или NULL', 'Недопустимый флаг 5 отклонён');
END//

-- P2. Продажа с картой и без неё, нехватка товара и откат при сбое начисления.
SET @t='2026-11-27 15:00:00'//
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    IF EXISTS (SELECT 1 FROM receipt WHERE shop_id=2 AND created_at=@t) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Для теста нужна исходная копия без продаж в выбранную секунду';
    END IF;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        CALL sp_create_sale(2,2,101,2,100,2,@t,3,@id,@sum,@qty,@bonus);
    END;
    INSERT INTO test_results VALUES ('P2.3', msg='Недостаточный остаток в магазине'
        AND NOT EXISTS (SELECT 1 FROM receipt WHERE shop_id=2 AND created_at=@t), 'Продажа 100 шт. при запасе 4 отклонена');

    SET msg = '';
    -- Временная копия отклоняет начисление после записи оплаты и чека.
    CREATE TEMPORARY TABLE test_bonus LIKE bonus_operation;
    ALTER TABLE test_bonus ADD CONSTRAINT test_bonus_failure CHECK (amount <> 21.06);
    ALTER TABLE test_bonus RENAME TO bonus_operation;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 4025 GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        CALL sp_create_sale(2,2,101,2,2,2,@t,3,@id,@sum,@qty,@bonus);
    END;
    INSERT INTO test_results VALUES ('P2.4', INSTR(msg,'test_bonus_failure')>0 AND @@in_transaction=0
        AND NOT EXISTS (SELECT 1 FROM cash_operation WHERE operation_date=@t)
        AND NOT EXISTS (SELECT 1 FROM stock_operation WHERE operation_date=@t)
        AND NOT EXISTS (SELECT 1 FROM receipt WHERE created_at=@t), 'При отказе начислить бонусы продажа отменена');
    DROP TEMPORARY TABLE bonus_operation;
END//
DELIMITER ;

CALL sp_create_sale(2,2,101,2,2,2,@t,3,@id,@sum,@qty,@bonus);
SELECT cash_operation_id, stock_operation_id INTO @cash,@stock FROM receipt WHERE receipt_id=@id;
INSERT INTO test_results VALUES ('P2.1', @sum=702 AND @qty=2 AND @bonus=21.06 AND EXISTS (
    SELECT 1 FROM receipt r JOIN receipt_item i USING(receipt_id)
    JOIN cash_operation c ON c.cash_operation_id=r.cash_operation_id
    JOIN stock_operation s ON s.stock_operation_id=i.stock_operation_id
    JOIN bonus_operation b ON b.receipt_id=r.receipt_id
    WHERE r.receipt_id=@id AND i.total_amount=702 AND r.total_amount=702
      AND c.amount=702 AND s.quantity=2 AND b.amount=21.06), 'Продажа на 702 ₽, остаток 2 шт., начислено 21,06 бонуса');

-- Клиент № 11 без карты. Его покупка на секунду позже не входит в период P3.
CALL sp_create_sale(2,2,101,2,1,11,DATE_ADD(@t,INTERVAL 1 SECOND),3,@id2,@sum,@qty,@bonus);
SELECT cash_operation_id, stock_operation_id INTO @cash2,@stock2 FROM receipt WHERE receipt_id=@id2;
INSERT INTO test_results VALUES ('P2.2', @sum=351 AND @qty=1 AND @bonus=0
    AND NOT EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id=@id2),
    'Покупка без карты уменьшила запас без начисления бонусов');

-- P3. Создаём расхождение только в оплате пробного чека на 702 ₽.
UPDATE cash_operation SET amount=700 WHERE cash_operation_id=@cash;
CALL sp_close_period(@t,@t,2,NULL,NULL,'RASCET',@n,@l,@s,@d,@e,@w);
INSERT INTO test_results VALUES ('P3.1', @n=1 AND @s=702 AND @d=2 AND @e=0
    AND (SELECT amount=700 FROM cash_operation WHERE cash_operation_id=@cash)
    AND (SELECT posted_at IS NULL FROM receipt WHERE receipt_id=@id),
    'Расчёт нашёл разницу 2 ₽ без изменения оплаты и проведения чека');

CALL sp_close_period(@t,@t,2,NULL,NULL,'PROVEDENIE',@n,@l,@s,@d,@e,@w);
INSERT INTO test_results VALUES ('P3.2', @n=1 AND @l=1 AND @s=702 AND @d=2 AND @e=0 AND @w=0
    AND (SELECT amount=702 FROM cash_operation WHERE cash_operation_id=@cash)
    AND (SELECT total_amount=702 AND posted_at IS NOT NULL FROM receipt WHERE receipt_id=@id)
    AND (SELECT posted_at IS NULL FROM receipt WHERE receipt_id=@id2),
    'Оплата исправлена с 700 до 702 ₽, проведён только чек за выбранную секунду');

SELECT posted_at INTO @posted FROM receipt WHERE receipt_id=@id;
CALL sp_close_period(@t,@t,2,NULL,NULL,'PROVEDENIE',@n,@l,@s,@d,@e,@w);
INSERT INTO test_results VALUES ('P3.3', @n=0 AND @s=0 AND @e=0 AND @w=1
    AND @l=0 AND @d=0 AND (SELECT posted_at=@posted FROM receipt WHERE receipt_id=@id)
    AND (SELECT amount=702 FROM cash_operation WHERE cash_operation_id=@cash),
    'Повторное проведение пропустило чек без дублей');

DELIMITER //
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
        CALL sp_close_period(@t,@t,2,NULL,NULL,'POST',@n,@l,@s,@d,@e,@w);
    END;
    INSERT INTO test_results VALUES ('P3.4', msg='Режим должен быть RASCET или PROVEDENIE',
        'Неизвестный режим закрытия отклонён');
END//
DELIMITER ;

-- P2 и P3 фиксируют изменения сами. Удаляем данные по номерам пробных чеков.
START TRANSACTION;
DELETE FROM bonus_operation WHERE receipt_id IN (@id,@id2);
DELETE FROM receipt_item WHERE receipt_id IN (@id,@id2);
DELETE FROM receipt WHERE receipt_id IN (@id,@id2);
DELETE FROM stock_operation WHERE stock_operation_id IN (@stock,@stock2);
DELETE FROM cash_operation WHERE cash_operation_id IN (@cash,@cash2);
COMMIT;

-- Если HeidiSQL скрыл итог за вкладками процедур, повторите эти два SELECT в том же сеансе.
SELECT IF(ok,'PASS','FAIL') AS Статус, code AS Тест, expected AS Ожидание
FROM test_results ORDER BY FIELD(LEFT(code,1),'Q','T','P'), BINARY code;
SELECT COUNT(*) AS Тестов, SUM(IF(ok,1,0)) AS Пройдено, SUM(IF(ok,0,1)) AS Ошибок FROM test_results;
