SET NAMES utf8mb4;
USE IST04_Project;

-- Запустить целиком после 04–06 в свободном подключении MariaDB с автокоммитом.
-- 30 проверок на девять объектов. Чек 2032 для ручного показа не требуется.
-- Тесты T и дополнительный контакт откатываются. P2 и P3 делают COMMIT сами,
-- поэтому в конце удаляются только созданные здесь покупки. Номера могут иметь пропуски.
DROP TEMPORARY TABLE IF EXISTS test_results;
CREATE TEMPORARY TABLE test_results (
    code CHAR(4) PRIMARY KEY, ok BOOLEAN, expected VARCHAR(150)
) ENGINE=MEMORY;

DELIMITER //
BEGIN NOT ATOMIC
    IF @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Для автотестов нужно свободное подключение с автокоммитом';
    END IF;
    -- Q1. Несколько контактов одного клиента не должны дублировать строку карты.
    BEGIN
        DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
        START TRANSACTION;
        INSERT INTO contact (client_id,phone_number) VALUES (1,'+7 (000) 215-40-99');
        INSERT INTO test_results VALUES
        ('Q1.1', (SELECT COUNT(*) = 1 AND MIN(`ФИО Клиента`) = 'Летунова Кристина'
                   AND MIN(Телефон) = '+7 (000) 215-40-01, +7 (000) 215-40-99'
                   AND MIN(Email) = 'client1@wine-retail.invalid'
                 FROM client_card_contacts WHERE `Бонусная карта` = 'BONUS000001'), 'Карта BONUS000001 — одна строка с двумя телефонами и почтой'),
        ('Q1.2', NOT EXISTS (SELECT 1 FROM client_card_contacts WHERE `Бонусная карта` = 'BONUS999999'), 'Неизвестная карта не даёт строк'),
        ('Q1.3', EXISTS (SELECT 1 FROM client_card_contacts WHERE `ФИО Клиента`='Мартынова Вероника'
                 AND `Бонусная карта` IS NULL AND Телефон IS NULL AND Email IS NULL),
                 'Клиент без карты и контактов остаётся в списке');
        ROLLBACK;
    END;
END//
DELIMITER ;

-- Q2. Считаем эталон независимо по чекам, включая дополнительные продажи, исключая возвраты.
SELECT COUNT(*), SUM(r.total_amount) INTO @net_count,@net_sales
FROM receipt r WHERE NOT EXISTS (SELECT 1 FROM sale_return f WHERE f.receipt_id=r.receipt_id);
INSERT INTO test_results VALUES
('Q2.1', (SELECT COUNT(*)=2 AND COUNT(DISTINCT Магазин)=2 AND MIN(`Выручка магазина`)=2098
           AND MAX(`Выручка магазина`)=2098 AND SUM(`Количество чеков`)=2
         FROM shop_sales_summary WHERE `Место в рейтинге`=48), 'Две точки с выручкой по 2 098 ₽ делят 48-е место'),
('Q2.2', (SELECT SUM(`Место в рейтинге`=49)=0 AND SUM(`Место в рейтинге`=50
           AND `Выручка магазина`=0 AND `Средний чек`=0 AND `Количество чеков`=0 AND `Доля в выручке, %`=0
           AND Адрес='Краснодарский край, Краснодар, Улица Виноградных Террас, д. 54, пом. 1Н')=1
         FROM shop_sales_summary), 'Место 49 пропущено, № 50 в Краснодаре без продаж занимает 50-е место'),
('Q2.3', (SELECT COUNT(*)=50 AND COUNT(DISTINCT Адрес)=50 AND COUNT(DISTINCT `Категория магазина`)=3
           AND SUM(`Количество чеков`)=@net_count AND SUM(`Выручка магазина`)=@net_sales
           AND SUM(`Общая выручка сети`=@net_sales)=50 AND ABS(SUM(`Доля в выручке, %`)-100)<=0.25
         FROM shop_sales_summary), 'Свод 50 магазинов сходится с чеками без возвратов, сумма округлённых долей близка к 100%');

-- Q3. Два поставщика одного товара не должны удваивать продажи.
INSERT INTO test_results VALUES
('Q3.1', (SELECT `Кол-во поставщиков`=2 AND `Продано единиц`=6 AND `Общая выручка`=6594
           AND `Кол-во чеков`=2 AND `Текущая цена`=1099 AND `Остаток на складе`=5
           AND `Статус спроса`='Средний спрос' AND `Статус наличия`='Заканчивается'
         FROM product_sales_summary WHERE Артикул='ALC-0042'), 'ALC-0042 — средний спрос, продано 6 шт. на 6 594 ₽, осталось 5 шт.'),
('Q3.2', NOT EXISTS (SELECT 1 FROM product_sales_summary WHERE Артикул='NO-SUCH-SKU'), 'Неизвестный артикул не даёт строк'),
('Q3.3', (SELECT COUNT(*)=50 AND COUNT(DISTINCT Артикул)=50 AND SUM(`Общая выручка`)=@net_sales
           AND SUM(Артикул='ALC-0044' AND `Остаток на складе`=10 AND `Статус наличия`='В наличии'
               AND `Кол-во чеков`=0 AND `Продано единиц`=0 AND `Общая выручка`=0)=1
         FROM product_sales_summary), 'Каждый товар учтён один раз, включая ALC-0044 без продаж. Выручка без возвратов сходится');

-- Изменения откатываются вместе с пробным чеком. Результаты остаются в таблице MEMORY.
DELIMITER //
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    DECLARE accepted, rejected, nonempty BOOLEAN;
    IF @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Перед автотестами завершите открытую транзакцию';
    END IF;
    BEGIN
        DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
        START TRANSACTION;

        -- T1. Проверяем записанное значение и точную причину каждого отказа.
        INSERT INTO job_position(name,salary) VALUES ('  Старший кассир  ',75000);
        INSERT INTO test_results VALUES ('T1.1', (SELECT BINARY name = BINARY 'Старший кассир' AND salary=75000
            FROM job_position WHERE job_position_id=LAST_INSERT_ID()), 'Пробелы по краям удалены, оклад сохранён');
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
            INSERT INTO job_position(name,salary) VALUES ('   ',75000);
            SET rejected = msg='Укажите наименование должности', msg='';
            INSERT INTO job_position(name,salary) VALUES (NULL,75000);
        END;
        INSERT INTO test_results VALUES ('T1.2', rejected AND msg='Укажите наименование должности',
            'Пробелы и NULL вместо названия отклонены');
        SET msg='';
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
            INSERT INTO job_position(name,salary) VALUES ('Контролёр',0);
            SET rejected = msg='Оклад должен быть положительным', msg='';
            INSERT INTO job_position(name,salary) VALUES ('Контролёр',-1);
        END;
        INSERT INTO test_results VALUES ('T1.3', rejected AND msg='Оклад должен быть положительным',
            'Нулевой и отрицательный оклад отклонены');

        -- T2. Более поздняя цена 799 ₽ не должна заменять августовскую цену 749 ₽.
        UPDATE receipt_item SET quantity=2, total_amount=1 WHERE receipt_item_id=2 AND product_id=1;
        INSERT INTO test_results VALUES ('T2.1', (SELECT quantity=2 AND total_amount=1498 FROM receipt_item
            WHERE receipt_item_id=2 AND product_id=1), 'Цена на дату чека даёт 2 × 749 = 1 498 ₽');
        SET msg='';
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
            INSERT INTO receipt_item(receipt_id,product_id,quantity) VALUES (2,1,0);
            SET rejected = msg='Количество должно быть положительным', msg='';
            UPDATE receipt_item SET quantity=-1 WHERE receipt_item_id=2 AND product_id=1;
        END;
        INSERT INTO test_results VALUES ('T2.2', rejected AND msg='Количество должно быть положительным'
            AND (SELECT quantity=2 AND total_amount=1498 FROM receipt_item WHERE receipt_item_id=2 AND product_id=1),
            'Запрещены вставка нуля и отрицательное количество при изменении строки');

        -- T3. Итог пересчитывается отдельным UPDATE после изменения позиций.
        UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=2;
        INSERT INTO test_results VALUES ('T3.1', (SELECT total_amount=1592 FROM receipt WHERE receipt_id=2),
            'Итог чека № 2 равен 1 498 + 94 = 1 592 ₽');
        UPDATE receipt SET total_amount=1 WHERE receipt_id=1;
        INSERT INTO test_results VALUES ('T3.2', (SELECT total_amount=799 FROM receipt WHERE receipt_id=1),
            'Вместо 1 ₽ в чеке № 1 осталось 799 ₽');

        -- Цена начинает действовать ровно в момент пробного чека. 1,005 × 799 = 802,995.
        INSERT INTO stock_operation(product_id,shop_id,warehouse_type_id,operation_type,quantity,operation_date)
        VALUES (1,1,1,0,1.005,'2026-09-01 00:00:00');
        SET @movement=LAST_INSERT_ID();
        INSERT INTO receipt(employee_id,cash_operation_id,stock_operation_id,shop_id,created_at)
        SELECT employee_id,cash_operation_id,@movement,shop_id,'2026-09-01 00:00:00' FROM receipt WHERE receipt_id=1;
        SET @trial=LAST_INSERT_ID();
        INSERT INTO receipt_item(receipt_id,product_id,stock_operation_id,quantity,total_amount)
        VALUES (@trial,1,@movement,1.005,1);
        UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=@trial;
        SET accepted = (SELECT total_amount=803 FROM receipt_item WHERE receipt_id=@trial);
        SET nonempty = (SELECT total_amount=803 FROM receipt WHERE receipt_id=@trial);
        DELETE FROM receipt_item WHERE receipt_id=@trial;
        UPDATE receipt SET receipt_id=receipt_id WHERE receipt_id=@trial;
        INSERT INTO test_results VALUES ('T3.3', nonempty AND (SELECT total_amount=0 FROM receipt WHERE receipt_id=@trial),
            'После добавления строки итог 803 ₽, после удаления последней позиции — 0 ₽');

        UPDATE receipt SET created_at='2026-05-31 23:59:59' WHERE receipt_id=@trial;
        SET msg='';
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg = MESSAGE_TEXT;
            INSERT INTO receipt_item(receipt_id,product_id,quantity) VALUES (@trial,1,1);
        END;
        INSERT INTO test_results VALUES ('T2.3', accepted AND msg='На момент продажи цена не установлена',
            'В момент смены цены 1,005 × 799 округлено до 803 ₽. До первой цены продажа запрещена');
        ROLLBACK;
    END;
END//

-- P1–P3. В локальной версии OUT отключает лишние таблицы. На сервере P3
-- дополнительно выводит четыре отчёта. Итоги тестов в обоих случаях одинаковы.
BEGIN NOT ATOMIC
    DECLARE msg TEXT DEFAULT '';
    DECLARE failure TEXT DEFAULT NULL;
    DECLARE prev_output VARCHAR(32) DEFAULT @ist04_output;
    DECLARE t DATETIME DEFAULT '2026-11-27 15:10:00';
    DECLARE sale_id, second_id, third_id, shortage_id, failed_id, payment INT;
    DECLARE initial_stock DECIMAL(12,3);
    DECLARE valid BOOLEAN;
    DECLARE bonus_copy, cash_copy BOOLEAN DEFAULT FALSE;
    IF @@in_transaction OR NOT @@autocommit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Для автотестов нужно свободное подключение с автокоммитом';
    END IF;
    -- P2 и P3 работают в отдельные три секунды. Не используем 15:00:00 чека 2032.
    IF EXISTS (SELECT 1 FROM receipt WHERE created_at BETWEEN t AND t + INTERVAL 2 SECOND)
       OR EXISTS (SELECT 1 FROM cash_operation WHERE operation_date=t)
       OR EXISTS (SELECT 1 FROM stock_operation WHERE operation_date=t) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Интервал автотестов занят. Используйте копию исходных данных';
    END IF;
    SELECT SUM(IF(operation_type IN (1,2),quantity,-quantity)) INTO initial_stock
    FROM stock_operation WHERE shop_id=2 AND product_id=101;
    IF COALESCE(initial_stock,0)<2 OR initial_stock>=100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Для теста P2 нужны от 2 до 99 штопоров в магазине № 2';
    END IF;

    BEGIN
        -- При неожиданной ошибке сначала убираем созданные тестом документы, затем сообщаем причину.
        DECLARE EXIT HANDLER FOR SQLEXCEPTION
        BEGIN
            GET DIAGNOSTICS CONDITION 1 failure=MESSAGE_TEXT;
            ROLLBACK;
        END;
        SET @ist04_output='OUT';

        -- P1. Сравниваем штат на границе увольнения и без фильтра по статусу.
        CALL sp_get_staff_roster('2026-11-01',1,1,@n,@fund);
        INSERT INTO test_results VALUES ('P1.1', @n=50 AND @fund=3250000, 'На 1 ноября работают 50 кассиров, фонд 3 250 000 ₽');
        CALL sp_get_staff_roster('2026-05-31',1,1,@n,@fund);
        SET valid = @n=51 AND @fund=3315000;
        CALL sp_get_staff_roster('2026-06-01',1,1,@n,@fund);
        SET valid = valid AND @n=50 AND @fund=3250000;
        CALL sp_get_staff_roster('2026-06-01',NULL,0,@n,@fund);
        INSERT INTO test_results VALUES ('P1.2', valid AND @n=60 AND @fund=4017000,
            '31 мая работает 51 кассир, 1 июня — 50. Без фильтра все 60 сотрудников, фонд 4 017 000 ₽');
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg=MESSAGE_TEXT;
            CALL sp_get_staff_roster(NULL,NULL,5,@n,@fund);
        END;
        INSERT INTO test_results VALUES ('P1.3', msg='Допустимы только 0, 1 или NULL', 'Недопустимый флаг 5 отклонён');

        -- P2. До записи и при позднем сбое ни одна часть продажи не должна остаться в базе.
        SET msg='';
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg=MESSAGE_TEXT;
            CALL sp_create_sale(2,2,101,2,100,2,t,3,shortage_id,@sum,@qty,@bonus);
        END;
        INSERT INTO test_results VALUES ('P2.3', msg='Недостаточный остаток в магазине' AND @@in_transaction=0
            AND NOT EXISTS (SELECT 1 FROM receipt WHERE created_at=t)
            AND NOT EXISTS (SELECT 1 FROM cash_operation WHERE operation_date=t)
            AND NOT EXISTS (SELECT 1 FROM stock_operation WHERE operation_date=t),
            'Продажа 100 шт. отклонена без оплаты, чека и списания');

        -- Ошибку вызываем в последней записи P2. Ограничение существует только в этом сеансе.
        SET msg='';
        CREATE TEMPORARY TABLE test_bonus LIKE bonus_operation;
        ALTER TABLE test_bonus ADD CONSTRAINT test_bonus_failure CHECK (amount <> 21.06);
        ALTER TABLE test_bonus RENAME TO bonus_operation;
        SET bonus_copy=TRUE;
        BEGIN
            DECLARE CONTINUE HANDLER FOR 4025 GET DIAGNOSTICS CONDITION 1 msg=MESSAGE_TEXT;
            CALL sp_create_sale(2,2,101,2,2,2,t,3,failed_id,@sum,@qty,@bonus);
        END;
        INSERT INTO test_results VALUES ('P2.4', INSTR(msg,'test_bonus_failure')>0 AND @@in_transaction=0
            AND NOT EXISTS (SELECT 1 FROM cash_operation WHERE operation_date=t)
            AND NOT EXISTS (SELECT 1 FROM stock_operation WHERE operation_date=t)
            AND NOT EXISTS (SELECT 1 FROM receipt WHERE created_at=t)
            AND NOT EXISTS (SELECT 1 FROM bonus_operation), 'Отказ начисления после создания чека откатывает всю продажу');
        DROP TEMPORARY TABLE bonus_operation;
        SET bonus_copy=FALSE;

        CALL sp_create_sale(2,2,101,2,2,2,t,3,sale_id,@sum,@qty,@bonus);
        SELECT cash_operation_id INTO payment FROM receipt WHERE receipt_id=sale_id;
        INSERT INTO test_results VALUES ('P2.1', @sum=702 AND @qty=initial_stock-2 AND @bonus=21.06 AND EXISTS (
            SELECT 1 FROM receipt r JOIN receipt_item i USING(receipt_id)
            JOIN cash_operation c ON c.cash_operation_id=r.cash_operation_id
            JOIN stock_operation s ON s.stock_operation_id=i.stock_operation_id
            JOIN bonus_operation b ON b.receipt_id=r.receipt_id
            WHERE r.receipt_id=sale_id AND r.created_at=t AND r.shop_id=2 AND r.client_id=2
              AND i.product_id=101 AND i.quantity=2 AND i.total_amount=702 AND r.total_amount=702
              AND c.amount=702 AND c.operation_type=1 AND s.quantity=2 AND s.operation_type=0
              AND s.product_id=101 AND s.shop_id=2 AND s.warehouse_type_id=2 AND s.operation_date=t
              AND b.operation_type=1 AND b.amount=21.06), 'По карте списаны 2 штопора, чек и оплата 702 ₽, начислено 21,06 бонуса');

        -- Две соседние продажи другого товара нужны и для проверки отката одного чека в P3.
        CALL sp_create_sale(2,2,1,2,1,11,t + INTERVAL 1 SECOND,3,second_id,@sum,@qty,@bonus);
        SET valid = @sum=799 AND @bonus=0 AND EXISTS (SELECT 1 FROM receipt
            WHERE receipt_id=second_id AND client_id=11 AND bonus_rate=0 AND total_amount=799);
        CALL sp_create_sale(2,2,1,2,2,NULL,t + INTERVAL 2 SECOND,NULL,third_id,@sum,@qty,@bonus);
        INSERT INTO test_results VALUES ('P2.2', valid AND @sum=1598 AND @bonus=0
            AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id=third_id AND client_id IS NULL AND bonus_rate=0)
            AND NOT EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id IN (second_id,third_id)),
            'У покупателя без карты и анонимного покупателя нет бонусных движений');

        -- P3. Магазин № 2 в Московской области. Товар 101 поставляет № 1.
        UPDATE cash_operation SET amount=700 WHERE cash_operation_id=payment;
        CALL sp_close_period(t,t,2,1,NULL,'RASCET',@n,@l,@s,@d,@e,@w);
        SET valid = @n=0 AND @s=0 AND @e=0;
        CALL sp_close_period(t,t,2,NULL,7,'RASCET',@n,@l,@s,@d,@e,@w);
        SET valid = valid AND @n=0 AND @s=0 AND @e=0;
        CALL sp_close_period(t,t,2,2,1,'RASCET',@n,@l,@s,@d,@e,@w);
        INSERT INTO test_results VALUES ('P3.1', valid AND @n=1 AND @l=1 AND @s=702 AND @d=2 AND @e=0 AND @w=0
            AND (SELECT amount=700 FROM cash_operation WHERE cash_operation_id=payment)
            AND (SELECT posted_at IS NULL AND total_amount=702 FROM receipt WHERE receipt_id=sale_id),
            'Фильтры региона и поставщика работают. Расчёт нашёл 2 ₽ без изменения оплаты и чека');

        CALL sp_close_period(t,t,2,NULL,NULL,'PROVEDENIE',@n,@l,@s,@d,@e,@w);
        INSERT INTO test_results VALUES ('P3.2', @n=1 AND @l=1 AND @s=702 AND @d=2 AND @e=0 AND @w=0
            AND (SELECT amount=702 FROM cash_operation WHERE cash_operation_id=payment)
            AND (SELECT total_amount=702 AND posted_at IS NOT NULL FROM receipt WHERE receipt_id=sale_id)
            AND (SELECT COUNT(*)=2 FROM receipt WHERE receipt_id IN (second_id,third_id) AND posted_at IS NULL),
            'Проведён один чек за выбранную секунду. Оплата исправлена с 700 до 702 ₽');

        SELECT posted_at INTO @posted FROM receipt WHERE receipt_id=sale_id;
        CALL sp_close_period(t,t,2,NULL,NULL,'PROVEDENIE',@n,@l,@s,@d,@e,@w);
        INSERT INTO test_results VALUES ('P3.3', @n=0 AND @s=0 AND @e=0 AND @w=1 AND @l=0 AND @d=0
            AND (SELECT posted_at=@posted FROM receipt WHERE receipt_id=sale_id)
            AND (SELECT amount=702 FROM cash_operation WHERE cash_operation_id=payment)
            AND (SELECT COUNT(*)=1 FROM bonus_operation WHERE receipt_id=sale_id)
            AND (SELECT COUNT(*)=1 FROM stock_operation WHERE shop_id=2 AND product_id=101 AND operation_date=t),
            'При повторе одно предупреждение, без повторного списания, начисления и изменения оплаты');

        SET msg='';
        BEGIN
            DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 msg=MESSAGE_TEXT;
            CALL sp_close_period(t,t,2,NULL,NULL,'POST',@n,@l,@s,@d,@e,@w);
            SET valid = msg='Режим должен быть RASCET или PROVEDENIE', msg='';
            CALL sp_close_period(t + INTERVAL 1 SECOND,t,2,NULL,NULL,'RASCET',@n,@l,@s,@d,@e,@w);
        END;
        INSERT INTO test_results VALUES ('P3.4', valid AND msg='Недопустимые границы отчётного периода',
            'Отклонены режим POST и период с началом после окончания');

        -- После установки posted_at имитируем сбой исправления первой оплаты.
        -- Временная касса запрещает 799 ₽, но разрешает исправление следующего чека до 1 598 ₽.
        CREATE TEMPORARY TABLE test_cash LIKE cash_operation;
        INSERT INTO test_cash SELECT c.* FROM cash_operation c JOIN receipt r USING(cash_operation_id)
            WHERE r.receipt_id IN (second_id,third_id);
        UPDATE test_cash SET amount=amount-1;
        ALTER TABLE test_cash ADD CONSTRAINT test_cash_failure CHECK (amount<>799);
        ALTER TABLE test_cash RENAME TO cash_operation;
        SET cash_copy=TRUE;
        CALL sp_close_period(t + INTERVAL 1 SECOND,t + INTERVAL 2 SECOND,2,2,7,'PROVEDENIE',@n,@l,@s,@d,@e,@w);
        INSERT INTO test_results VALUES ('P3.5', @n=1 AND @l=1 AND @s=1598 AND @d=1 AND @e=1 AND @w=0
            AND (SELECT r.posted_at IS NULL AND c.amount=798 FROM receipt r JOIN cash_operation c USING(cash_operation_id)
                 WHERE r.receipt_id=second_id)
            AND (SELECT r.posted_at IS NOT NULL AND c.amount=1598 FROM receipt r JOIN cash_operation c USING(cash_operation_id)
                 WHERE r.receipt_id=third_id),
            'SAVEPOINT отменяет проведение ошибочного чека, следующий чек исправлен и проведён');
        DROP TEMPORARY TABLE cash_operation;
        SET cash_copy=FALSE;
    END;

    SET @ist04_output=prev_output;
    IF bonus_copy THEN DROP TEMPORARY TABLE bonus_operation; END IF;
    IF cash_copy THEN DROP TEMPORARY TABLE cash_operation; END IF;

    -- Не трогаем чужие продажи, даже если они попали в тот же интервал.
    CREATE TEMPORARY TABLE test_sales AS
        SELECT receipt_id, cash_operation_id, stock_operation_id FROM receipt
        WHERE receipt_id IN (sale_id,second_id,third_id,shortage_id,failed_id)
          AND shop_id=2 AND created_at BETWEEN t AND t + INTERVAL 2 SECOND;
    BEGIN
        DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
        START TRANSACTION;
        DELETE b FROM bonus_operation b JOIN test_sales t USING(receipt_id);
        DELETE i FROM receipt_item i JOIN test_sales t USING(receipt_id);
        DELETE r FROM receipt r JOIN test_sales t USING(receipt_id);
        DELETE s FROM stock_operation s JOIN test_sales t USING(stock_operation_id);
        DELETE c FROM cash_operation c JOIN test_sales t USING(cash_operation_id);
        COMMIT;
    END;
    DROP TEMPORARY TABLE test_sales;
    IF failure IS NOT NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=failure; END IF;
END//
DELIMITER ;

SELECT IF(ok,'PASS','FAIL') AS Статус, code AS Тест, expected AS Ожидание
FROM test_results ORDER BY FIELD(LEFT(code,1),'Q','T','P'), BINARY code;
SELECT COUNT(*) AS Тестов, SUM(IF(ok,1,0)) AS Пройдено, SUM(IF(ok,0,1)) AS Ошибок FROM test_results;
