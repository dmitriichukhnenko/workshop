-- Учебное наполнение MySQL. Персональные данные и банковские реквизиты вымышлены.
-- Запуск после 04_schema.sql и 06_logic.sql, одним подключением без --force.

SET NAMES utf8mb4;
USE wine_retail;
START TRANSACTION;

-- География, должности, товары, цены и склады.
INSERT INTO `country` (`country_id`, `name`) VALUES
	(1, 'Россия'),
	(2, 'Беларусь'),
	(3, 'Армения'),
	(4, 'Грузия'),
	(5, 'Франция'),
	(6, 'Италия'),
	(7, 'Испания'),
	(8, 'Германия'),
	(9, 'Португалия'),
	(10, 'Чили');

INSERT INTO `job_position` (`job_position_id`, `name`, `salary`) VALUES
	(1, 'Продавец-кассир', 65000.00),
	(2, 'Старший продавец', 72000.00),
	(3, 'Администратор магазина', 85000.00),
	(4, 'Директор магазина', 110000.00),
	(5, 'Товаровед', 75000.00),
	(6, 'Кладовщик', 60000.00),
	(7, 'Грузчик', 55000.00),
	(8, 'Мерчандайзер', 62000.00),
	(9, 'Бухгалтер', 90000.00),
	(10, 'Менеджер по закупкам', 95000.00);

INSERT INTO `product` (`product_id`, `name`, `description`, `sku`, `barcode`) VALUES
	(1, 'Вино «Южная лоза» красное сухое, 0,75 л', 'Красное сухое вино; крепость 13%.', 'ALC-0001', '2900000000018'),
	(2, 'Вино «Белый берег» белое сухое, 0,75 л', 'Белое сухое вино; крепость 12%.', 'ALC-0002', '2900000000025'),
	(3, 'Вино «Розовый сад» розовое полусухое, 0,75 л', 'Розовое полусухое вино; крепость 11,5%.', 'ALC-0003', '2900000000032'),
	(4, 'Игристое «Золотой вечер» брют, 0,75 л', 'Белое игристое вино брют; крепость 12%.', 'ALC-0004', '2900000000049'),
	(5, 'Водка «Северный стандарт», 0,5 л', 'Водка; крепость 40%.', 'ALC-0005', '2900000000056'),
	(6, 'Коньяк «Дубовая бочка» 5 лет, 0,5 л', 'Коньяк пятилетний; крепость 40%.', 'ALC-0006', '2900000000063'),
	(7, 'Виски «Старый мельник», 0,7 л', 'Купажированный виски; крепость 40%.', 'ALC-0007', '2900000000070'),
	(8, 'Ром «Карибский ветер» светлый, 0,7 л', 'Светлый ром; крепость 40%.', 'ALC-0008', '2900000000087'),
	(9, 'Джин «Можжевеловый лес», 0,7 л', 'Сухой джин; крепость 40%.', 'ALC-0009', '2900000000094'),
	(10, 'Пиво «Янтарное» светлое, 0,5 л', 'Светлое фильтрованное пиво; крепость 4,5%.', 'ALC-0010', '2900000000100');

INSERT INTO `warehouse_type` (`warehouse_type_id`, `name`) VALUES
	(1, 'Основной склад'),
	(2, 'Склад торгового зала'),
	(3, 'Резервный склад'),
	(4, 'Распределительный склад'),
	(5, 'Транзитный склад'),
	(6, 'Склад интернет-заказов'),
	(7, 'Склад оптовых заказов'),
	(8, 'Склад сезонного запаса'),
	(9, 'Склад ответственного хранения'),
	(10, 'Склад временного хранения');

INSERT INTO `region` (`region_id`, `country_id`, `name`) VALUES
	(1, 1, 'Москва'),
	(2, 1, 'Московская область'),
	(3, 1, 'Санкт-Петербург'),
	(4, 1, 'Ленинградская область'),
	(5, 1, 'Республика Татарстан'),
	(6, 1, 'Нижегородская область'),
	(7, 1, 'Свердловская область'),
	(8, 1, 'Новосибирская область'),
	(9, 1, 'Ростовская область'),
	(10, 1, 'Краснодарский край');

INSERT INTO `product_price` (`product_price_id`, `product_id`, `price_date`, `price`) VALUES
	(1, 1, '2026-09-01 00:00:00', 799.00),
	(2, 2, '2026-09-01 00:00:00', 749.00),
	(3, 3, '2026-09-01 00:00:00', 699.00),
	(4, 4, '2026-09-01 00:00:00', 999.00),
	(5, 5, '2026-09-01 00:00:00', 549.00),
	(6, 6, '2026-09-01 00:00:00', 1299.00),
	(7, 7, '2026-09-01 00:00:00', 1899.00),
	(8, 8, '2026-09-01 00:00:00', 1599.00),
	(9, 9, '2026-09-01 00:00:00', 1499.00),
	(10, 10, '2026-09-01 00:00:00', 129.00);

INSERT INTO `settlement` (`settlement_id`, `region_id`, `name`) VALUES
	(1, 1, 'Москва'),
	(2, 2, 'Химки'),
	(3, 3, 'Санкт-Петербург'),
	(4, 4, 'Гатчина'),
	(5, 5, 'Казань'),
	(6, 6, 'Нижний Новгород'),
	(7, 7, 'Екатеринбург'),
	(8, 8, 'Новосибирск'),
	(9, 9, 'Ростов-на-Дону'),
	(10, 10, 'Краснодар');

INSERT INTO `street` (`street_id`, `settlement_id`, `name`) VALUES
    (1, 1, 'Учебная улица 01'),
    (2, 2, 'Учебная улица 02'),
    (3, 3, 'Учебная улица 03'),
    (4, 4, 'Учебная улица 04'),
    (5, 5, 'Учебная улица 05'),
    (6, 6, 'Учебная улица 06'),
    (7, 7, 'Учебная улица 07'),
    (8, 8, 'Учебная улица 08'),
    (9, 9, 'Учебная улица 09'),
    (10, 10, 'Учебная улица 10');

INSERT INTO `house` (`house_id`, `street_id`, `number`) VALUES
    (1, 1, 'Т-101'),
    (2, 2, 'Т-102'),
    (3, 3, 'Т-103'),
    (4, 4, 'Т-104'),
    (5, 5, 'Т-105'),
    (6, 6, 'Т-106'),
    (7, 7, 'Т-107'),
    (8, 8, 'Т-108'),
    (9, 9, 'Т-109'),
    (10, 10, 'Т-110');

INSERT INTO `apartment` (`apartment_id`, `house_id`, `number`) VALUES
    (1, 1, 'Т-ПОМ-01'),
    (2, 2, 'Т-ПОМ-02'),
    (3, 3, 'Т-ПОМ-03'),
    (4, 4, 'Т-ПОМ-04'),
    (5, 5, 'Т-ПОМ-05'),
    (6, 6, 'Т-ПОМ-06'),
    (7, 7, 'Т-ПОМ-07'),
    (8, 8, 'Т-ПОМ-08'),
    (9, 9, 'Т-ПОМ-09'),
    (10, 10, 'Т-ПОМ-10'),
    (11, 1, 'Т-ПОМ-11'),
    (12, 2, 'Т-ПОМ-12'),
    (13, 3, 'Т-ПОМ-13'),
    (14, 4, 'Т-ПОМ-14'),
    (15, 5, 'Т-ПОМ-15'),
    (16, 6, 'Т-ПОМ-16'),
    (17, 7, 'Т-ПОМ-17'),
    (18, 8, 'Т-ПОМ-18'),
    (19, 9, 'Т-ПОМ-19'),
    (20, 10, 'Т-ПОМ-20'),
    (21, 1, 'Т-ПОМ-21'),
    (22, 2, 'Т-ПОМ-22'),
    (23, 3, 'Т-ПОМ-23'),
    (24, 4, 'Т-ПОМ-24');

INSERT INTO product(product_id,name,description,sku,barcode) VALUES
    (101,'Штопор складной','Сопутствующий товар: ручной штопор.','ACC-0001','2900000010192'),
    (102,'Пробка вакуумная','Сопутствующий товар: многоразовая пробка.','ACC-0002','2900000010208');

INSERT INTO product_price(product_price_id,product_id,price_date,price) VALUES
    (101,101,'2026-09-01',390.00),(102,102,'2026-09-01',250.00);

UPDATE product SET max_discount_percent = 10 WHERE product_id IN (101,102);

-- Сотрудники, покупатели, поставщики и магазины.
INSERT INTO `client` (`client_id`, `surname`, `first_name`, `patronymic`, `birth_date`, `gender`, `bonus_card_number`) VALUES
    (1, 'Учебный-Клиент-01', 'Алексей', NULL, '1978-04-14', 1, '0099000001'),
    (2, 'Учебный-Клиент-02', 'Алина', NULL, '1979-07-15', 2, '0099000002'),
    (3, 'Учебный-Клиент-03', 'Алексей', NULL, '1980-10-16', 1, '0099000003'),
    (4, 'Учебный-Клиент-04', 'Алина', NULL, '1981-01-17', 2, '0099000004'),
    (5, 'Учебный-Клиент-05', 'Алексей', NULL, '1982-04-18', 1, '0099000005'),
    (6, 'Учебный-Клиент-06', 'Алина', NULL, '1983-07-19', 2, '0099000006'),
    (7, 'Учебный-Клиент-07', 'Алексей', NULL, '1984-10-20', 1, '0099000007'),
    (8, 'Учебный-Клиент-08', 'Алина', NULL, '1985-01-21', 2, '0099000008'),
    (9, 'Учебный-Клиент-09', 'Алексей', NULL, '1986-04-22', 1, '0099000009'),
    (10, 'Учебный-Клиент-10', 'Алина', NULL, '1987-07-23', 2, '0099000010'),
    (11, 'Учебный-Клиент-11', 'Алексей', NULL, '2011-10-24', 1, NULL);

INSERT INTO `supplier` (`supplier_id`, `legal_name`, `tax_id`, `registration_number`, `tax_registration_code`, `contact_person`) VALUES
    (1, 'ООО «Учебный поставщик 01»', '0000000019', '0000000000012', '000000100', 'Учебный представитель 01'),
    (2, 'ООО «Учебный поставщик 02»', '0000000026', '0000000000023', '000000200', 'Учебный представитель 02'),
    (3, 'ООО «Учебный поставщик 03»', '0000000033', '0000000000034', '000000300', 'Учебный представитель 03'),
    (4, 'ООО «Учебный поставщик 04»', '0000000041', '0000000000045', '000000400', 'Учебный представитель 04'),
    (5, 'ООО «Учебный поставщик 05»', '0000000058', '0000000000056', '000000500', 'Учебный представитель 05'),
    (6, 'ООО «Учебный поставщик 06»', '0000000065', '0000000000067', '000000600', 'Учебный представитель 06'),
    (7, 'ООО «Учебный поставщик 07»', '0000000072', '0000000000078', '000000700', 'Учебный представитель 07'),
    (8, 'ООО «Учебный поставщик 08»', '0000000080', '0000000000089', '000000800', 'Учебный представитель 08'),
    (9, 'ООО «Учебный поставщик 09»', '0000000097', '0000000000090', '000000900', 'Учебный представитель 09'),
    (10, 'ООО «Учебный поставщик 10»', '0000000107', '0000000000101', '000001000', 'Учебный представитель 10');

INSERT INTO bank (bank_id, name, tax_id, registration_number, domestic_bank_code, correspondent_account) VALUES
    (1, 'Тестовый банк 01', '0000000516', '0000000000518', '000000190', '00000000000000000102'),
    (2, 'Тестовый банк 02', '0000000523', '0000000000529', '000000290', '00000000000000000202'),
    (3, 'Тестовый банк 03', '0000000531', '0000000000530', '000000390', '00000000000000000302'),
    (4, 'Тестовый банк 04', '0000000548', '0000000000541', '000000490', '00000000000000000402'),
    (5, 'Тестовый банк 05', '0000000555', '0000000000551', '000000590', '00000000000000000502'),
    (6, 'Тестовый банк 06', '0000000562', '0000000000562', '000000690', '00000000000000000602'),
    (7, 'Тестовый банк 07', '0000000570', '0000000000573', '000000790', '00000000000000000702'),
    (8, 'Тестовый банк 08', '0000000587', '0000000000584', '000000890', '00000000000000000802'),
    (9, 'Тестовый банк 09', '0000000594', '0000000000595', '000000990', '00000000000000000902'),
    (10, 'Тестовый банк 10', '0000000604', '0000000000606', '000001090', '00000000000000001002');

INSERT INTO supplier_bank_account (supplier_bank_account_id, supplier_id, bank_id, settlement_account) VALUES
    (1, 1, 1, '00000000000000000101'),
    (2, 2, 2, '00000000000000000201'),
    (3, 3, 3, '00000000000000000301'),
    (4, 4, 4, '00000000000000000401'),
    (5, 5, 5, '00000000000000000501'),
    (6, 6, 6, '00000000000000000601'),
    (7, 7, 7, '00000000000000000701'),
    (8, 8, 8, '00000000000000000801'),
    (9, 9, 9, '00000000000000000901'),
    (10, 10, 10, '00000000000000001001');

INSERT INTO `supplier_product` (`supplier_id`, `product_id`) VALUES
	(1, 1),
	(2, 2),
	(3, 3),
	(4, 4),
	(5, 5),
	(6, 6),
	(7, 7),
	(8, 8),
	(9, 9),
	(10, 10);

INSERT INTO `employee` (`employee_id`, `surname`, `first_name`, `patronymic`, `birth_date`, `gender`, `employment_date`, `dismissal_date`, `social_insurance_number`, `tax_id`, `medical_book_number`, `job_position_id`, `registration_apartment_id`, `residential_apartment_id`) VALUES
    (1, 'Учебный-Сотрудник-01', 'Алексей', NULL, '1978-04-14', 1, '2024-01-01', NULL, '00090000156', '000000000185', 'ТЕСТ-МК-001', 1, 11, 11),
    (2, 'Учебный-Сотрудник-02', 'Алина', NULL, '1979-07-15', 2, '2024-02-01', NULL, '00090000257', '000000000259', 'ТЕСТ-МК-002', 1, 12, 12),
    (3, 'Учебный-Сотрудник-03', 'Алексей', NULL, '1980-10-16', 1, '2024-03-01', NULL, '00090000358', '000000000322', 'ТЕСТ-МК-003', 1, 13, 13),
    (4, 'Учебный-Сотрудник-04', 'Алина', NULL, '1981-01-17', 2, '2024-04-01', NULL, '00090000459', '000000000403', 'ТЕСТ-МК-004', 1, 14, 14),
    (5, 'Учебный-Сотрудник-05', 'Алексей', NULL, '1982-04-18', 1, '2024-05-01', NULL, '00090000560', '000000000570', 'ТЕСТ-МК-005', 1, 15, 15),
    (6, 'Учебный-Сотрудник-06', 'Алина', NULL, '1983-07-19', 2, '2024-06-01', NULL, '00090000661', '000000000643', 'ТЕСТ-МК-006', 1, 16, 16),
    (7, 'Учебный-Сотрудник-07', 'Алексей', NULL, '1984-10-20', 1, '2024-07-01', NULL, '00090000762', '000000000717', 'ТЕСТ-МК-007', 1, 17, 17),
    (8, 'Учебный-Сотрудник-08', 'Алина', NULL, '1985-01-21', 2, '2024-08-01', NULL, '00090000863', '000000000891', 'ТЕСТ-МК-008', 1, 18, 18),
    (9, 'Учебный-Сотрудник-09', 'Алексей', NULL, '1986-04-22', 1, '2024-09-01', NULL, '00090000964', '000000000964', 'ТЕСТ-МК-009', 1, 19, 19),
    (10, 'Учебный-Сотрудник-10', 'Алина', NULL, '1987-07-23', 2, '2024-10-01', NULL, '00090001057', '000000001069', 'ТЕСТ-МК-010', 1, 20, 20);

-- Некассовый персонал. Номера-заглушки не являются действительными СНИЛС или ИНН.
INSERT INTO employee (surname, first_name, birth_date, gender, employment_date,
                      social_insurance_number, tax_id, job_position_id,
                      registration_apartment_id, residential_apartment_id) VALUES
    ('Учебный-Сотрудник-11', 'Ирина', '1989-02-11', 2, '2024-06-01', '00000000001', '000000000001', 3, 21, 21),
    ('Учебный-Сотрудник-12', 'Игорь', '1990-03-12', 1, '2024-07-01', '00000000002', '000000000002', 5, 22, 22),
    ('Учебный-Сотрудник-13', 'Мария', '1991-04-13', 2, '2024-08-01', '00000000003', '000000000003', 6, 23, 23),
    ('Учебный-Сотрудник-14', 'Олег', '1992-05-14', 1, '2024-09-01', '00000000004', '000000000004', 10, 24, 24);

INSERT INTO `shop` (`shop_id`, `name`, `apartment_id`) VALUES
	(1, 'Винлаб — Москва', 1),
	(2, 'Винлаб — Химки', 2),
	(3, 'Винлаб — Санкт-Петербург', 3),
	(4, 'Винлаб — Гатчина', 4),
	(5, 'Винлаб — Казань', 5),
	(6, 'Винлаб — Нижний Новгород', 6),
	(7, 'Винлаб — Екатеринбург', 7),
	(8, 'Винлаб — Новосибирск', 8),
	(9, 'Винлаб — Ростов-на-Дону', 9),
	(10, 'Винлаб — Краснодар', 10);

INSERT INTO `contact` (`contact_id`, `client_id`, `employee_id`, `phone_number`, `email`) VALUES
    (1, 1, NULL, '+0-000-000-00-01', 'customer-01@wine-retail.invalid'),
    (2, 2, NULL, '+0-000-000-00-02', 'customer-02@wine-retail.invalid'),
    (3, 3, NULL, '+0-000-000-00-03', 'customer-03@wine-retail.invalid'),
    (4, 4, NULL, '+0-000-000-00-04', 'customer-04@wine-retail.invalid'),
    (5, 5, NULL, '+0-000-000-00-05', 'customer-05@wine-retail.invalid'),
    (6, 6, NULL, '+0-000-000-00-06', 'customer-06@wine-retail.invalid'),
    (7, 7, NULL, '+0-000-000-00-07', 'customer-07@wine-retail.invalid'),
    (8, 8, NULL, '+0-000-000-00-08', 'customer-08@wine-retail.invalid'),
    (9, 9, NULL, '+0-000-000-00-09', 'customer-09@wine-retail.invalid'),
    (10, 10, NULL, '+0-000-000-00-10', 'customer-10@wine-retail.invalid'),
    (11, NULL, 1, '+0-000-000-00-11', 'staff-11@wine-retail.invalid'),
    (12, NULL, 2, '+0-000-000-00-12', 'staff-12@wine-retail.invalid'),
    (13, NULL, 3, '+0-000-000-00-13', 'staff-13@wine-retail.invalid'),
    (14, NULL, 4, '+0-000-000-00-14', 'staff-14@wine-retail.invalid'),
    (15, NULL, 5, '+0-000-000-00-15', 'staff-15@wine-retail.invalid'),
    (16, NULL, 6, '+0-000-000-00-16', 'staff-16@wine-retail.invalid'),
    (17, NULL, 7, '+0-000-000-00-17', 'staff-17@wine-retail.invalid'),
    (18, NULL, 8, '+0-000-000-00-18', 'staff-18@wine-retail.invalid'),
    (19, NULL, 9, '+0-000-000-00-19', 'staff-19@wine-retail.invalid'),
    (20, NULL, 10, '+0-000-000-00-20', 'staff-20@wine-retail.invalid');

INSERT INTO supplier_product(supplier_id,product_id) VALUES (1,101),(2,102),(3,101),(3,102);


-- Для каждой из 12 позиций сохранена исходная цена с 1 сентября и добавлены
-- четыре более ранние цены. Это позволяет проверять выбор цены на дату.
INSERT INTO product_price (product_id, price_date, price)
SELECT pp.product_id, DATE_ADD('2026-05-01 00:00:00', INTERVAL h.months MONTH),
       ROUND(pp.price * (0.88 + h.months * 0.03), 2)
FROM product_price pp
CROSS JOIN (SELECT 0 AS months UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) h
WHERE pp.price_date = '2026-09-01 00:00:00'
ORDER BY pp.product_id, h.months;

CREATE TEMPORARY TABLE seed_sale (
    receipt_id INT NOT NULL PRIMARY KEY,
    employee_id INT NOT NULL,
    shop_id INT NOT NULL,
    client_id INT,
    sold_at DATETIME NOT NULL,
    bonus_rate DECIMAL(5,2) NOT NULL,
    product_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    unit_price DECIMAL(12,2) NOT NULL,
    discount_percent DECIMAL(5,2) NOT NULL,
    sale_stock_id INT NOT NULL,
    returned_at DATETIME
) ENGINE=InnoDB;

-- Исходные 52 продажи. Дата связанного складского расхода берётся из часа и даты чека.
INSERT INTO seed_sale (receipt_id, employee_id, shop_id, client_id, sold_at, bonus_rate,
                      product_id, warehouse_type_id, quantity, unit_price, discount_percent, sale_stock_id, returned_at) VALUES
    (1, 1, 1, 1, '2026-10-02 15:01:00', 5.00, 1, 1, 1.000, 799.00, 0, 11, NULL),
    (2, 2, 2, 2, '2026-10-03 15:02:00', 5.00, 2, 2, 2.000, 749.00, 0, 12, NULL),
    (3, 3, 3, 3, '2026-10-04 15:03:00', 5.00, 3, 3, 3.000, 699.00, 0, 13, NULL),
    (4, 4, 4, 4, '2026-10-05 15:04:00', 5.00, 4, 4, 1.000, 999.00, 0, 14, NULL),
    (5, 5, 5, 5, '2026-10-06 15:05:00', 5.00, 5, 5, 2.000, 549.00, 0, 15, NULL),
    (6, 6, 6, 6, '2026-10-07 15:06:00', 5.00, 6, 6, 1.000, 1299.00, 0, 16, NULL),
    (7, 7, 7, 7, '2026-10-08 15:07:00', 5.00, 7, 7, 1.000, 1899.00, 0, 17, NULL),
    (8, 8, 8, 8, '2026-10-09 15:08:00', 5.00, 8, 8, 2.000, 1599.00, 0, 18, NULL),
    (9, 9, 9, 9, '2026-10-10 15:09:00', 5.00, 9, 9, 1.000, 1499.00, 0, 19, NULL),
    (10, 10, 10, 10, '2026-10-11 15:10:00', 5.00, 10, 10, 6.000, 129.00, 0, 20, NULL),
    (11, 1, 1, 1, '2026-11-16 09:46:38', 3.00, 1, 1, 1.000, 799.00, 0, 21, NULL),
    (12, 1, 1, 1, '2026-11-16 09:46:40', 3.00, 1, 1, 1.000, 799.00, 0, 22, NULL),
    (101, 1, 1, 1, '2026-11-01 12:15:00', 3.00, 1, 1, 1.000, 799.00, 0, 101, NULL),
    (102, 2, 2, 2, '2026-11-01 13:50:00', 3.00, 2, 2, 2.000, 749.00, 0, 102, NULL),
    (103, 3, 3, 3, '2026-11-01 15:25:00', 3.00, 3, 3, 3.000, 699.00, 0, 103, NULL),
    (104, 4, 4, 4, '2026-11-01 17:00:00', 3.00, 4, 4, 1.000, 999.00, 0, 104, NULL),
    (105, 5, 5, 5, '2026-11-02 12:15:00', 3.00, 5, 5, 2.000, 549.00, 0, 105, NULL),
    (106, 6, 6, 6, '2026-11-02 13:50:00', 3.00, 6, 6, 3.000, 1299.00, 0, 106, NULL),
    (107, 7, 7, 7, '2026-11-02 15:25:00', 3.00, 7, 7, 1.000, 1899.00, 0, 107, NULL),
    (108, 8, 8, 8, '2026-11-02 17:00:00', 3.00, 8, 8, 2.000, 1599.00, 0, 108, NULL),
    (109, 9, 9, 9, '2026-11-03 12:15:00', 3.00, 9, 9, 3.000, 1499.00, 0, 109, NULL),
    (110, 10, 10, 10, '2026-11-03 13:50:00', 3.00, 10, 10, 1.000, 129.00, 0, 110, NULL),
    (111, 1, 1, 1, '2026-11-03 15:25:00', 3.00, 1, 1, 3.000, 799.00, 0, 111, NULL),
    (112, 2, 2, 2, '2026-11-03 17:00:00', 3.00, 2, 2, 1.000, 749.00, 0, 112, NULL),
    (113, 3, 3, 3, '2026-11-04 12:15:00', 3.00, 3, 3, 2.000, 699.00, 0, 113, NULL),
    (114, 4, 4, 4, '2026-11-04 13:50:00', 3.00, 4, 4, 3.000, 999.00, 0, 114, NULL),
    (115, 5, 5, 5, '2026-11-04 15:25:00', 3.00, 5, 5, 1.000, 549.00, 0, 115, NULL),
    (116, 6, 6, 6, '2026-11-04 17:00:00', 3.00, 6, 6, 2.000, 1299.00, 0, 116, NULL),
    (117, 7, 7, 7, '2026-11-05 12:15:00', 3.00, 7, 7, 3.000, 1899.00, 0, 117, NULL),
    (118, 8, 8, 8, '2026-11-05 13:50:00', 3.00, 8, 8, 1.000, 1599.00, 0, 118, NULL),
    (119, 9, 9, 9, '2026-11-05 15:25:00', 3.00, 9, 9, 2.000, 1499.00, 0, 119, NULL),
    (120, 10, 10, 10, '2026-11-05 17:00:00', 3.00, 10, 10, 3.000, 129.00, 0, 120, NULL),
    (121, 1, 1, 1, '2026-11-06 12:15:00', 3.00, 1, 1, 2.000, 799.00, 0, 121, NULL),
    (122, 2, 2, 2, '2026-11-06 13:50:00', 3.00, 2, 2, 3.000, 749.00, 0, 122, NULL),
    (123, 3, 3, 3, '2026-11-06 15:25:00', 3.00, 3, 3, 1.000, 699.00, 0, 123, NULL),
    (124, 4, 4, 4, '2026-11-06 17:00:00', 3.00, 4, 4, 2.000, 999.00, 0, 124, NULL),
    (125, 5, 5, 5, '2026-11-07 12:15:00', 3.00, 5, 5, 3.000, 549.00, 0, 125, NULL),
    (126, 6, 6, 6, '2026-11-07 13:50:00', 3.00, 6, 6, 1.000, 1299.00, 0, 126, NULL),
    (127, 7, 7, 7, '2026-11-07 15:25:00', 3.00, 7, 7, 2.000, 1899.00, 0, 127, NULL),
    (128, 8, 8, 8, '2026-11-07 17:00:00', 3.00, 8, 8, 3.000, 1599.00, 0, 128, NULL),
    (129, 9, 9, 9, '2026-11-08 12:15:00', 3.00, 9, 9, 1.000, 1499.00, 0, 129, NULL),
    (130, 10, 10, 10, '2026-11-08 13:50:00', 3.00, 10, 10, 2.000, 129.00, 0, 130, NULL),
    (131, 1, 1, 1, '2026-11-08 15:25:00', 3.00, 1, 1, 1.000, 799.00, 0, 131, NULL),
    (132, 2, 2, 2, '2026-11-08 17:00:00', 3.00, 2, 2, 2.000, 749.00, 0, 132, NULL),
    (133, 3, 3, 3, '2026-11-09 12:15:00', 3.00, 3, 3, 3.000, 699.00, 0, 133, NULL),
    (134, 4, 4, 4, '2026-11-09 13:50:00', 3.00, 4, 4, 1.000, 999.00, 0, 134, NULL),
    (135, 5, 5, 5, '2026-11-09 15:25:00', 3.00, 5, 5, 2.000, 549.00, 0, 135, NULL),
    (136, 6, 6, 6, '2026-11-09 17:00:00', 3.00, 6, 6, 3.000, 1299.00, 0, 136, NULL),
    (137, 7, 7, 7, '2026-11-10 12:15:00', 3.00, 7, 7, 1.000, 1899.00, 0, 137, NULL),
    (138, 8, 8, 8, '2026-11-10 13:50:00', 3.00, 8, 8, 2.000, 1599.00, 0, 138, NULL),
    (139, 9, 9, 9, '2026-11-10 15:25:00', 3.00, 9, 9, 3.000, 1499.00, 0, 139, NULL),
    (140, 10, 10, 10, '2026-11-10 17:00:00', 3.00, 10, 10, 1.000, 129.00, 0, 140, NULL);

-- 360 дополнительных чеков: преимущественно вино, затем крепкие напитки и пиво.
-- Для проверки возвратов оставлены те же 50 чеков только с аксессуарами.
-- Товар № 1 не добавляем в эту выборку, чтобы сохранить контрольные показатели Q3.
INSERT INTO seed_sale
WITH RECURSIVE seq AS (
    SELECT 0 AS n UNION ALL SELECT n + 1 FROM seq WHERE n < 359
), cohort AS (
    SELECT n, 1 + MOD(n, 10) AS location_id, n DIV 10 AS day_index,
           (n <= 343 AND MOD(n, 7) = 0) AS will_return
    FROM seq
), sample AS (
    SELECT n, location_id, day_index, will_return,
           MOD(n + day_index, 5) <> 0 AS has_card,
           MOD(day_index + 3 * location_id, 10) AS demand_band,
           TIMESTAMPADD(MINUTE, 35 * MOD(n, 13), TIMESTAMPADD(DAY, day_index, '2026-09-01 10:00:00')) AS sold_at
    FROM cohort
), basket AS (
    SELECT n, location_id, will_return, has_card, sold_at,
           CASE WHEN will_return OR MOD(n, 17) = 0 THEN 101 + MOD(day_index + location_id - 1, 2)
                WHEN demand_band < 5 THEN 2 + MOD(2 * day_index + location_id, 3)
                WHEN demand_band < 8 THEN 5 + MOD(day_index DIV 2 + 2 * location_id, 5)
                ELSE 10 END AS sku_id
    FROM sample
)
SELECT 1000 + n, location_id, location_id, IF(has_card, 1 + MOD(n DIV 3, 10), NULL),
       sold_at, IF(has_card, 3, 0), sku_id, IF(location_id = 2 AND sku_id < 101, 1, 2),
       CASE WHEN sku_id = 10 THEN 2 + MOD(n DIV 3, 5)
            WHEN sku_id BETWEEN 5 AND 9 THEN 1 + (MOD(n, 11) = 0)
            ELSE 1 + (MOD(n, 6) = 0) END,
       pp.price, CASE WHEN sku_id < 101 THEN 0 WHEN MOD(n, 8) = 0 THEN 10
                      WHEN MOD(n, 5) = 1 THEN 5 ELSE 0 END,
       1000 + n, IF(will_return, TIMESTAMPADD(DAY, 1 + MOD(n, 3), sold_at), NULL)
FROM basket
JOIN product_price pp ON pp.product_id = sku_id AND pp.price_date = '2026-09-01 00:00:00';

CREATE TEMPORARY TABLE seed_sale_line (
    receipt_item_id INT NOT NULL PRIMARY KEY,
    receipt_id INT NOT NULL,
    product_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    unit_price DECIMAL(12,2) NOT NULL,
    discount_percent DECIMAL(5,2) NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    stock_id INT NOT NULL,
    KEY ix_seed_line_receipt (receipt_id)
) ENGINE=InnoDB;

INSERT INTO seed_sale_line
SELECT receipt_id, receipt_id, product_id, warehouse_type_id, quantity, unit_price,
       discount_percent, ROUND(quantity * unit_price * (100 - discount_percent) / 100, 2), sale_stock_id
FROM seed_sale;

-- В каждом двенадцатом дополнительном чеке есть второй артикул.
-- Корзины с возвратом содержат только аксессуары, остальные могут быть смешанными.
INSERT INTO seed_sale_line
WITH extras AS (
    SELECT receipt_id, shop_id,
           CASE WHEN product_id IN (101, 102) THEN 203 - product_id
                WHEN product_id BETWEEN 2 AND 4 AND MOD((receipt_id - 1000) DIV 12, 3) <> 0
                    THEN 101 + MOD((receipt_id - 1000) DIV 12, 2)
                WHEN product_id BETWEEN 2 AND 4 THEN 10
                ELSE 2 + MOD((receipt_id - 1000) DIV 12, 3) END AS sku_id
    FROM seed_sale WHERE receipt_id >= 1000 AND MOD(receipt_id - 1000, 12) = 0
), extra_lines AS (
    SELECT receipt_id, shop_id, sku_id, IF(sku_id = 10, 2, 1) AS quantity
    FROM extras
)
SELECT receipt_id + 1000, receipt_id, sku_id, IF(shop_id = 2 AND sku_id < 101, 1, 2),
       quantity, pp.price, 0, quantity * pp.price, receipt_id + 1000
FROM extra_lines
JOIN product_price pp ON pp.product_id = sku_id AND pp.price_date = '2026-09-01 00:00:00';

INSERT INTO cash_operation (cash_operation_id, operation_type, amount, basis, operation_date)
SELECT s.receipt_id, 1, SUM(l.amount), CONCAT('Оплата чека №', s.receipt_id), s.sold_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id
GROUP BY s.receipt_id, s.sold_at ORDER BY s.receipt_id;

INSERT INTO receipt (receipt_id, employee_id, cash_operation_id, shop_id, created_at, total_amount, bonus_rate)
SELECT s.receipt_id, s.employee_id, s.receipt_id, s.shop_id, s.sold_at, c.amount, s.bonus_rate
FROM seed_sale s JOIN cash_operation c ON c.cash_operation_id = s.receipt_id;

INSERT INTO receipt_item
    (receipt_item_id, receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, discount_percent, total_amount)
SELECT receipt_item_id, receipt_id, product_id, warehouse_type_id, quantity, unit_price, discount_percent, amount
FROM seed_sale_line ORDER BY receipt_item_id;

INSERT INTO bonus_operation (bonus_operation_id, client_id, receipt_id, operation_type, amount, operation_date)
SELECT r.receipt_id, s.client_id, r.receipt_id, 1, ROUND(r.total_amount * r.bonus_rate / 100, 2), r.created_at
FROM receipt r JOIN seed_sale s ON s.receipt_id = r.receipt_id WHERE r.bonus_rate > 0 ORDER BY r.receipt_id;

INSERT INTO sale_return (receipt_id, employee_id, reason)
SELECT receipt_id, employee_id,
       CASE MOD(receipt_id, 3) WHEN 0 THEN 'Штопор или пробка не подошли'
           WHEN 1 THEN 'Не подошёл комплект' ELSE 'Возврат неиспользованного аксессуара' END
FROM seed_sale WHERE returned_at IS NOT NULL;

INSERT INTO cash_operation (cash_operation_id, refund_receipt_id, operation_type, amount, basis, operation_date)
SELECT 3000 + s.receipt_id, s.receipt_id, 0, r.total_amount, CONCAT('Возврат по чеку №', s.receipt_id), s.returned_at
FROM seed_sale s JOIN receipt r ON r.receipt_id = s.receipt_id WHERE s.returned_at IS NOT NULL;

INSERT INTO bonus_operation (bonus_operation_id, client_id, receipt_id, operation_type, amount, operation_date)
SELECT 3000 + s.receipt_id, b.client_id, s.receipt_id, 0, b.amount, s.returned_at
FROM seed_sale s JOIN bonus_operation b ON b.receipt_id = s.receipt_id AND b.operation_type = 1
WHERE s.returned_at IS NOT NULL;

CREATE TEMPORARY TABLE seed_movement (
    stock_operation_id INT NOT NULL PRIMARY KEY,
    product_id INT NOT NULL,
    shop_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    receipt_item_id INT,
    operation_type TINYINT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    operation_date DATETIME NOT NULL
) ENGINE=InnoDB;

-- 50 исходных поступлений. Месяц неполных приходных дат принят за октябрь 2026.
-- Для товаров 7–9 начальные поставки покрывают исходные продажи и дают остатки 0, 4 и 25 единиц.
INSERT INTO seed_movement (stock_operation_id, product_id, shop_id, warehouse_type_id,
                          receipt_item_id, operation_type, quantity, operation_date) VALUES
    (1, 1, 1, 1, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (2, 2, 2, 2, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (3, 3, 3, 3, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (4, 4, 4, 4, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (5, 5, 5, 5, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (6, 6, 6, 6, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (7, 7, 7, 7, NULL, 1, 8.000, '2026-10-01 09:00:00'),
    (8, 8, 8, 8, NULL, 1, 14.000, '2026-10-01 09:00:00'),
    (9, 9, 9, 9, NULL, 1, 35.000, '2026-10-01 09:00:00'),
    (10, 10, 10, 10, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (601, 101, 1, 1, NULL, 1, 6.000, '2026-10-04 09:00:00'),
    (602, 101, 2, 1, NULL, 1, 8.000, '2026-10-04 09:00:00'),
    (603, 101, 3, 1, NULL, 1, 10.000, '2026-10-04 09:00:00'),
    (604, 101, 4, 1, NULL, 1, 12.000, '2026-10-04 09:00:00'),
    (605, 101, 5, 1, NULL, 1, 5.000, '2026-10-04 09:00:00'),
    (606, 101, 6, 1, NULL, 1, 7.000, '2026-10-04 09:00:00'),
    (607, 101, 7, 1, NULL, 1, 9.000, '2026-10-04 09:00:00'),
    (608, 101, 8, 1, NULL, 1, 11.000, '2026-10-04 09:00:00'),
    (609, 101, 9, 1, NULL, 1, 4.000, '2026-10-04 09:00:00'),
    (610, 101, 10, 1, NULL, 1, 6.000, '2026-10-04 09:00:00'),
    (611, 102, 1, 1, NULL, 1, 7.000, '2026-10-11 09:00:00'),
    (612, 102, 2, 1, NULL, 1, 9.000, '2026-10-11 09:00:00'),
    (613, 102, 3, 1, NULL, 1, 11.000, '2026-10-11 09:00:00'),
    (614, 102, 4, 1, NULL, 1, 4.000, '2026-10-11 09:00:00'),
    (615, 102, 5, 1, NULL, 1, 6.000, '2026-10-11 09:00:00'),
    (616, 102, 6, 1, NULL, 1, 8.000, '2026-10-11 09:00:00'),
    (617, 102, 7, 1, NULL, 1, 10.000, '2026-10-11 09:00:00'),
    (618, 102, 8, 1, NULL, 1, 12.000, '2026-10-11 09:00:00'),
    (619, 102, 9, 1, NULL, 1, 5.000, '2026-10-11 09:00:00'),
    (620, 102, 10, 1, NULL, 1, 7.000, '2026-10-11 09:00:00'),
    (621, 101, 1, 1, NULL, 1, 8.000, '2026-10-18 09:00:00'),
    (622, 101, 2, 1, NULL, 1, 10.000, '2026-10-18 09:00:00'),
    (623, 101, 3, 1, NULL, 1, 12.000, '2026-10-18 09:00:00'),
    (624, 101, 4, 1, NULL, 1, 5.000, '2026-10-18 09:00:00'),
    (625, 101, 5, 1, NULL, 1, 7.000, '2026-10-18 09:00:00'),
    (626, 101, 6, 1, NULL, 1, 9.000, '2026-10-18 09:00:00'),
    (627, 101, 7, 1, NULL, 1, 11.000, '2026-10-18 09:00:00'),
    (628, 101, 8, 1, NULL, 1, 4.000, '2026-10-18 09:00:00'),
    (629, 101, 9, 1, NULL, 1, 6.000, '2026-10-18 09:00:00'),
    (630, 101, 10, 1, NULL, 1, 8.000, '2026-10-18 09:00:00'),
    (631, 102, 1, 1, NULL, 1, 9.000, '2026-10-25 09:00:00'),
    (632, 102, 2, 1, NULL, 1, 11.000, '2026-10-25 09:00:00'),
    (633, 102, 3, 1, NULL, 1, 4.000, '2026-10-25 09:00:00'),
    (634, 102, 4, 1, NULL, 1, 6.000, '2026-10-25 09:00:00'),
    (635, 102, 5, 1, NULL, 1, 8.000, '2026-10-25 09:00:00'),
    (636, 102, 6, 1, NULL, 1, 10.000, '2026-10-25 09:00:00'),
    (637, 102, 7, 1, NULL, 1, 12.000, '2026-10-25 09:00:00'),
    (638, 102, 8, 1, NULL, 1, 5.000, '2026-10-25 09:00:00'),
    (639, 102, 9, 1, NULL, 1, 7.000, '2026-10-25 09:00:00'),
    (640, 102, 10, 1, NULL, 1, 9.000, '2026-10-25 09:00:00');

INSERT INTO seed_movement
SELECT 700 + 2 * shop_id + product_id - 101, product_id, shop_id, 2, NULL, 1,
       35 + MOD(shop_id + product_id, 5) * 2, '2026-09-01 08:00:00'
FROM shop CROSS JOIN product WHERE product_id IN (101, 102);

-- Поставка утром первого дня продажи покрывает весь дополнительный объём.
-- Для товаров 7–9 дополнительный объём поступает под продажи, остаток остаётся от исходной поставки.
-- В магазине № 2 напитки из дополнительной выборки размещены на складе № 1,
-- чтобы не менять исходный остаток товара № 2 на складе № 2.
INSERT INTO seed_movement
SELECT 800 + 10 * (s.shop_id - 1) + l.product_id, l.product_id, s.shop_id, l.warehouse_type_id, NULL, 1,
       SUM(l.quantity) + CASE WHEN l.product_id BETWEEN 7 AND 9 THEN 0
                             ELSE 10 + 2 * MOD(s.shop_id + l.product_id, 5) END,
       TIMESTAMP(DATE(MIN(s.sold_at)), '08:00:00')
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id
WHERE s.receipt_id >= 1000 AND l.product_id BETWEEN 2 AND 10
GROUP BY l.product_id, s.shop_id, l.warehouse_type_id;

INSERT INTO seed_movement
SELECT l.stock_id, l.product_id, s.shop_id, l.warehouse_type_id, l.receipt_item_id, 0, l.quantity, s.sold_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id;

INSERT INTO seed_movement
SELECT 3000 + l.receipt_item_id, l.product_id, s.shop_id, l.warehouse_type_id, l.receipt_item_id, 2,
       l.quantity, s.returned_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id WHERE s.returned_at IS NOT NULL;

-- T2 проверяет остаток после каждого движения. Порядок важен и при одинаковом времени.
INSERT INTO stock_operation (stock_operation_id, product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
SELECT stock_operation_id, product_id, shop_id, warehouse_type_id, receipt_item_id,
       operation_type, quantity, operation_date
FROM seed_movement ORDER BY operation_date, operation_type DESC, stock_operation_id;

-- 50 завершённых сверок. На каждую приходится один оплаченный невозвращённый чек.
CREATE TEMPORARY TABLE seed_closed_receipt (
    receipt_id INT NOT NULL PRIMARY KEY,
    run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL
) ENGINE=InnoDB;
INSERT INTO seed_closed_receipt
SELECT receipt_id, CONCAT('00000000-0000-4000-8000-', LPAD(receipt_id, 12, '0'))
FROM seed_sale WHERE receipt_id >= 1000 AND returned_at IS NULL ORDER BY receipt_id LIMIT 50;

INSERT INTO period_close (run_id, period_start, period_end, shop_id, mode, closed_at)
SELECT s.run_id, DATE(r.created_at), TIMESTAMP(DATE(r.created_at), '23:59:59'), r.shop_id,
       'POST', DATE(r.created_at) + INTERVAL 1 DAY
FROM seed_closed_receipt s JOIN receipt r ON r.receipt_id = s.receipt_id;

-- Границы выборки позволяют обновить чеки по первичному ключу при SQL_SAFE_UPDATES.
SELECT MIN(receipt_id), MAX(receipt_id)
INTO @seed_close_first, @seed_close_last
FROM seed_closed_receipt;

UPDATE receipt r
SET r.period_close_run_id = (
    SELECT s.run_id FROM seed_closed_receipt s WHERE s.receipt_id = r.receipt_id
)
WHERE r.receipt_id BETWEEN @seed_close_first AND @seed_close_last
  AND r.period_close_run_id IS NULL
  AND NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = r.receipt_id);

INSERT INTO audit_log (run_id, event_time, receipt_id, event_level, event_code, message_text)
SELECT s.run_id, p.closed_at, IF(e.seq = 2, s.receipt_id, NULL), 'INFO', e.code, e.message
FROM seed_closed_receipt s JOIN period_close p ON p.run_id = s.run_id
CROSS JOIN (
    SELECT 1 AS seq, 'START' AS code, 'Открыта сверка учебного периода' AS message
    UNION ALL SELECT 2, 'RECEIPT_POSTED', 'Суммы оплаты, чека и строк совпали'
    UNION ALL SELECT 3, 'FINISH', 'Сверка завершена'
) e
ORDER BY s.receipt_id, e.seq;

DROP TEMPORARY TABLE seed_closed_receipt, seed_movement, seed_sale_line, seed_sale;
COMMIT;

-- Точные количества в таблицах после установки.
SELECT 'apartment' AS `Таблица`, COUNT(*) AS `Число строк` FROM apartment
UNION ALL
SELECT 'audit_log' AS table_name, COUNT(*) AS row_count FROM audit_log
UNION ALL
SELECT 'bank' AS table_name, COUNT(*) AS row_count FROM bank
UNION ALL
SELECT 'bonus_operation' AS table_name, COUNT(*) AS row_count FROM bonus_operation
UNION ALL
SELECT 'cash_operation' AS table_name, COUNT(*) AS row_count FROM cash_operation
UNION ALL
SELECT 'client' AS table_name, COUNT(*) AS row_count FROM client
UNION ALL
SELECT 'contact' AS table_name, COUNT(*) AS row_count FROM contact
UNION ALL
SELECT 'country' AS table_name, COUNT(*) AS row_count FROM country
UNION ALL
SELECT 'employee' AS table_name, COUNT(*) AS row_count FROM employee
UNION ALL
SELECT 'house' AS table_name, COUNT(*) AS row_count FROM house
UNION ALL
SELECT 'job_position' AS table_name, COUNT(*) AS row_count FROM job_position
UNION ALL
SELECT 'period_close' AS table_name, COUNT(*) AS row_count FROM period_close
UNION ALL
SELECT 'product' AS table_name, COUNT(*) AS row_count FROM product
UNION ALL
SELECT 'product_price' AS table_name, COUNT(*) AS row_count FROM product_price
UNION ALL
SELECT 'receipt' AS table_name, COUNT(*) AS row_count FROM receipt
UNION ALL
SELECT 'receipt_item' AS table_name, COUNT(*) AS row_count FROM receipt_item
UNION ALL
SELECT 'region' AS table_name, COUNT(*) AS row_count FROM region
UNION ALL
SELECT 'sale_return' AS table_name, COUNT(*) AS row_count FROM sale_return
UNION ALL
SELECT 'settlement' AS table_name, COUNT(*) AS row_count FROM settlement
UNION ALL
SELECT 'shop' AS table_name, COUNT(*) AS row_count FROM shop
UNION ALL
SELECT 'stock_operation' AS table_name, COUNT(*) AS row_count FROM stock_operation
UNION ALL
SELECT 'street' AS table_name, COUNT(*) AS row_count FROM street
UNION ALL
SELECT 'supplier' AS table_name, COUNT(*) AS row_count FROM supplier
UNION ALL
SELECT 'supplier_bank_account' AS table_name, COUNT(*) AS row_count FROM supplier_bank_account
UNION ALL
SELECT 'supplier_product' AS table_name, COUNT(*) AS row_count FROM supplier_product
UNION ALL
SELECT 'warehouse_type' AS table_name, COUNT(*) AS row_count FROM warehouse_type
ORDER BY `Таблица`;
