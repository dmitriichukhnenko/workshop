SET NAMES utf8mb4;
CREATE DATABASE IST04_Project CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE IST04_Project;

CREATE TABLE country (
    country_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL COMMENT 'Название страны',
    PRIMARY KEY (country_id),
    UNIQUE KEY uq_country_name (name)
) ENGINE=InnoDB COMMENT='Страна';

CREATE TABLE region (
    region_id INT NOT NULL AUTO_INCREMENT,
    country_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Наименование региона',
    PRIMARY KEY (region_id),
    UNIQUE KEY uq_region_country_name (country_id, name),
    CONSTRAINT fk_region_country_id FOREIGN KEY (country_id) REFERENCES country (country_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Регион';

CREATE TABLE settlement (
    settlement_id INT NOT NULL AUTO_INCREMENT,
    region_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Наименование населённого пункта',
    PRIMARY KEY (settlement_id),
    KEY ix_settlement_region_name (region_id, name),
    CONSTRAINT fk_settlement_region_id FOREIGN KEY (region_id) REFERENCES region (region_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Населённый пункт';

CREATE TABLE street (
    street_id INT NOT NULL AUTO_INCREMENT,
    settlement_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Название улицы',
    PRIMARY KEY (street_id),
    UNIQUE KEY uq_street_settlement_name (settlement_id, name),
    CONSTRAINT fk_street_settlement_id FOREIGN KEY (settlement_id) REFERENCES settlement (settlement_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Улица';

CREATE TABLE house (
    house_id INT NOT NULL AUTO_INCREMENT,
    street_id INT NOT NULL,
    number VARCHAR(32) NOT NULL COMMENT 'Номер или обозначение дома',
    PRIMARY KEY (house_id),
    UNIQUE KEY uq_house_street_number (street_id, number),
    CONSTRAINT fk_house_street_id FOREIGN KEY (street_id) REFERENCES street (street_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Дом';

CREATE TABLE apartment (
    apartment_id INT NOT NULL AUTO_INCREMENT,
    house_id INT NOT NULL,
    number VARCHAR(32) NOT NULL COMMENT 'Номер квартиры или помещения',
    PRIMARY KEY (apartment_id),
    UNIQUE KEY uq_apartment_house_number (house_id, number),
    CONSTRAINT fk_apartment_house_id FOREIGN KEY (house_id) REFERENCES house (house_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Квартира / помещение';

CREATE TABLE shop (
    shop_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(150) NOT NULL COMMENT 'Наименование магазина',
    apartment_id INT NOT NULL COMMENT 'Адрес магазина через адресную иерархию',
    PRIMARY KEY (shop_id),
    UNIQUE KEY uq_shop_name (name),
    CONSTRAINT fk_shop_apartment_id FOREIGN KEY (apartment_id) REFERENCES apartment (apartment_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Магазины';

CREATE TABLE client (
    client_id INT NOT NULL AUTO_INCREMENT,
    surname VARCHAR(64) NOT NULL COMMENT 'Фамилия',
    first_name VARCHAR(32) NOT NULL COMMENT 'Имя',
    patronymic VARCHAR(64) DEFAULT NULL COMMENT 'Отчество',
    birth_date DATE NOT NULL COMMENT 'Дата рождения',
    gender TINYINT DEFAULT NULL COMMENT '1 — мужской, 2 — женский',
    bonus_card_number VARCHAR(32) DEFAULT NULL COMMENT 'Текстовое значение с ведущими нулями',
    PRIMARY KEY (client_id),
    UNIQUE KEY uq_client_card (bonus_card_number),
    CONSTRAINT chk_client_gender CHECK (gender IN (1, 2)),
    CONSTRAINT chk_client_card CHECK (bonus_card_number <> '')
) ENGINE=InnoDB COMMENT='Клиенты';

CREATE TABLE job_position (
    job_position_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL COMMENT 'Наименование должности',
    salary DECIMAL(12,2) NOT NULL COMMENT 'Оклад',
    PRIMARY KEY (job_position_id),
    UNIQUE KEY uq_job_position_name (name),
    CONSTRAINT chk_job_name CHECK (CHAR_LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_job_salary CHECK (salary > 0)
) ENGINE=InnoDB COMMENT='Должность';

CREATE TABLE employee (
    employee_id INT NOT NULL AUTO_INCREMENT,
    surname VARCHAR(64) NOT NULL COMMENT 'Фамилия',
    first_name VARCHAR(32) NOT NULL COMMENT 'Имя',
    patronymic VARCHAR(64) DEFAULT NULL COMMENT 'Отчество',
    birth_date DATE NOT NULL,
    gender TINYINT DEFAULT NULL COMMENT '1 — мужской, 2 — женский',
    employment_date DATE NOT NULL COMMENT 'Дата начала работы',
    dismissal_date DATE DEFAULT NULL COMMENT 'Дата увольнения',
    social_insurance_number CHAR(11) NOT NULL COMMENT 'СНИЛС, только цифры',
    tax_id CHAR(12) NOT NULL COMMENT 'ИНН физического лица',
    medical_book_number VARCHAR(32) DEFAULT NULL COMMENT 'Номер медицинской книжки',
    job_position_id INT NOT NULL,
    registration_apartment_id INT NOT NULL,
    residential_apartment_id INT NOT NULL,
    PRIMARY KEY (employee_id),
    UNIQUE KEY uq_employee_social_insurance_number (social_insurance_number),
    UNIQUE KEY uq_employee_tax_id (tax_id),
    KEY ix_employee_position_dates (job_position_id, employment_date, dismissal_date),
    CONSTRAINT chk_employee_gender CHECK (gender IN (1, 2)),
    CONSTRAINT chk_employee_dates CHECK (birth_date < employment_date AND (dismissal_date IS NULL OR dismissal_date >= employment_date)),
    CONSTRAINT fk_employee_job_position_id FOREIGN KEY (job_position_id) REFERENCES job_position (job_position_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_employee_registration_apartment FOREIGN KEY (registration_apartment_id) REFERENCES apartment (apartment_id) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT fk_employee_residential_apartment FOREIGN KEY (residential_apartment_id) REFERENCES apartment (apartment_id) ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB COMMENT='Сотрудники';

CREATE TABLE contact (
    contact_id INT NOT NULL AUTO_INCREMENT,
    client_id INT DEFAULT NULL,
    employee_id INT DEFAULT NULL,
    phone_number VARCHAR(32) DEFAULT NULL COMMENT 'Номер телефона',
    email VARCHAR(254) DEFAULT NULL COMMENT 'Адрес электронной почты',
    PRIMARY KEY (contact_id),
    CONSTRAINT chk_contact_owner CHECK ((client_id IS NULL) <> (employee_id IS NULL)),
    CONSTRAINT chk_contact_channel CHECK (NULLIF(TRIM(phone_number), '') IS NOT NULL OR NULLIF(TRIM(email), '') IS NOT NULL),
    CONSTRAINT fk_contact_client_id FOREIGN KEY (client_id) REFERENCES client (client_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_contact_employee_id FOREIGN KEY (employee_id) REFERENCES employee (employee_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Контакты';

CREATE TABLE supplier (
    supplier_id INT NOT NULL AUTO_INCREMENT,
    legal_name VARCHAR(255) NOT NULL COMMENT 'Наименование юридического лица',
    tax_id CHAR(10) NOT NULL,
    registration_number CHAR(13) NOT NULL,
    tax_registration_code CHAR(9) NOT NULL,
    contact_person VARCHAR(200) NOT NULL COMMENT 'Контактное лицо',
    PRIMARY KEY (supplier_id),
    UNIQUE KEY uq_supplier_tax_id (tax_id),
    UNIQUE KEY uq_supplier_registration_number (registration_number)
) ENGINE=InnoDB COMMENT='Поставщик';

CREATE TABLE bank (
    bank_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(200) NOT NULL,
    tax_id CHAR(10) NOT NULL,
    registration_number CHAR(13) NOT NULL,
    domestic_bank_code CHAR(9) NOT NULL,
    correspondent_account CHAR(20) NOT NULL,
    PRIMARY KEY (bank_id),
    UNIQUE KEY uq_bank_domestic_bank_code (domestic_bank_code),
    UNIQUE KEY uq_bank_tax_id (tax_id),
    UNIQUE KEY uq_bank_registration_number (registration_number)
) ENGINE=InnoDB;

CREATE TABLE supplier_bank_account (
    supplier_bank_account_id INT NOT NULL AUTO_INCREMENT,
    supplier_id INT NOT NULL,
    bank_id INT NOT NULL,
    settlement_account CHAR(20) NOT NULL COMMENT 'Расчётный счёт поставщика',
    PRIMARY KEY (supplier_bank_account_id),
    UNIQUE KEY uq_account_at_bank (bank_id, settlement_account),
    CONSTRAINT fk_supplier_bank_account_supplier_id FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_account_bank FOREIGN KEY (bank_id) REFERENCES bank (bank_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Банковские реквизиты поставщика';

CREATE TABLE product (
    product_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(200) NOT NULL COMMENT 'Наименование',
    description TEXT COMMENT 'Описание',
    sku VARCHAR(64) NOT NULL COMMENT 'Артикул',
    barcode VARCHAR(32) DEFAULT NULL COMMENT 'Штрих-код, включая ведущие нули',
    max_discount_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00 COMMENT 'Лимит при подготовке акционного прайса',
    PRIMARY KEY (product_id),
    UNIQUE KEY uq_product_sku (sku),
    UNIQUE KEY uq_product_barcode (barcode),
    CONSTRAINT chk_product_sku CHECK (CHAR_LENGTH(TRIM(sku)) > 0),
    CONSTRAINT chk_product_discount_limit CHECK (max_discount_percent BETWEEN 0 AND 10)
) ENGINE=InnoDB COMMENT='Номенклатура';

CREATE TABLE supplier_product (
    supplier_id INT NOT NULL,
    product_id INT NOT NULL,
    PRIMARY KEY (supplier_id, product_id),
    KEY ix_supplier_product_product (product_id, supplier_id),
    CONSTRAINT fk_supplier_product_supplier_id FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_supplier_product_product_id FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Поставщик — номенклатура (M:N)';

CREATE TABLE product_price (
    product_price_id INT NOT NULL AUTO_INCREMENT,
    product_id INT NOT NULL,
    price_date DATETIME NOT NULL COMMENT 'Дата начала действия цены',
    price DECIMAL(12,2) NOT NULL COMMENT 'Цена',
    PRIMARY KEY (product_price_id),
    UNIQUE KEY uq_product_price_date (product_id, price_date),
    CONSTRAINT chk_price_positive CHECK (price > 0),
    CONSTRAINT fk_product_price_product_id FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Цена';

CREATE TABLE warehouse_type (
    warehouse_type_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(100) NOT NULL COMMENT 'Наименование вида',
    PRIMARY KEY (warehouse_type_id),
    UNIQUE KEY uq_warehouse_type_name (name)
) ENGINE=InnoDB COMMENT='Вид склада';

-- Ссылки на возврат добавляем после создания sale_return.
CREATE TABLE cash_operation (
    cash_operation_id INT NOT NULL AUTO_INCREMENT,
    operation_type TINYINT NOT NULL COMMENT '1 — оплата, 0 — выплата по возврату',
    amount DECIMAL(12,2) NOT NULL,
    basis VARCHAR(255) NOT NULL,
    operation_date DATETIME NOT NULL,
    refund_receipt_id INT DEFAULT NULL,
    PRIMARY KEY (cash_operation_id),
    UNIQUE KEY uq_cash_refund_receipt (refund_receipt_id),
    CONSTRAINT chk_cash_type CHECK ((operation_type = 1 AND refund_receipt_id IS NULL) OR (operation_type = 0 AND refund_receipt_id IS NOT NULL)),
    CONSTRAINT chk_cash_amount CHECK (amount > 0)
) ENGINE=InnoDB COMMENT='Кассовая операция';

CREATE TABLE stock_operation (
    stock_operation_id INT NOT NULL AUTO_INCREMENT,
    product_id INT NOT NULL,
    shop_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    operation_type TINYINT NOT NULL COMMENT '0 — продажа, 1 — поставка, 2 — возврат, 3 — корректирующий расход',
    quantity DECIMAL(12,3) NOT NULL,
    operation_date DATETIME NOT NULL COMMENT 'Полный момент движения, включая год и месяц',
    refund_receipt_id INT DEFAULT NULL,
    PRIMARY KEY (stock_operation_id),
    KEY ix_stock_position_date (product_id, shop_id, operation_date, operation_type),
    KEY ix_stock_period (operation_type, operation_date, shop_id, product_id),
    CONSTRAINT chk_stock_quantity CHECK (quantity > 0),
    CONSTRAINT chk_stock_type CHECK (operation_type IN (0, 1, 2, 3)),
    CONSTRAINT chk_stock_source CHECK ((operation_type = 2) = (refund_receipt_id IS NOT NULL)),
    CONSTRAINT fk_stock_product FOREIGN KEY (product_id) REFERENCES product (product_id),
    CONSTRAINT fk_stock_shop FOREIGN KEY (shop_id) REFERENCES shop (shop_id),
    CONSTRAINT fk_stock_warehouse FOREIGN KEY (warehouse_type_id) REFERENCES warehouse_type (warehouse_type_id)
) ENGINE=InnoDB COMMENT='Складское движение';

-- Если оплата связана с несколькими чеками, её сумму сверяют вручную.
CREATE TABLE receipt (
    receipt_id INT NOT NULL AUTO_INCREMENT,
    employee_id INT NOT NULL,
    cash_operation_id INT NOT NULL,
    stock_operation_id INT NOT NULL COMMENT 'Основное списание по чеку',
    shop_id INT NOT NULL,
    client_id INT DEFAULT NULL,
    created_at DATETIME NOT NULL,
    total_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    bonus_rate DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (receipt_id),
    UNIQUE KEY uq_receipt_client (receipt_id, client_id),
    UNIQUE KEY uq_receipt_stock (stock_operation_id),
    KEY ix_receipt_cash (cash_operation_id),
    KEY ix_receipt_period (created_at, receipt_id),
    KEY ix_receipt_shop_period (shop_id, created_at, receipt_id),
    CONSTRAINT chk_receipt_total CHECK (total_amount >= 0),
    CONSTRAINT chk_receipt_rate CHECK (bonus_rate BETWEEN 0 AND 100),
    CONSTRAINT fk_receipt_employee FOREIGN KEY (employee_id) REFERENCES employee (employee_id),
    CONSTRAINT fk_receipt_shop FOREIGN KEY (shop_id) REFERENCES shop (shop_id),
    CONSTRAINT fk_receipt_client FOREIGN KEY (client_id) REFERENCES client (client_id),
    CONSTRAINT fk_receipt_cash FOREIGN KEY (cash_operation_id) REFERENCES cash_operation (cash_operation_id),
    CONSTRAINT fk_receipt_stock FOREIGN KEY (stock_operation_id) REFERENCES stock_operation (stock_operation_id)
) ENGINE=InnoDB COMMENT='Кассовый чек';

-- У позиции может быть собственное списание, помимо основного списания чека.
CREATE TABLE receipt_item (
    receipt_item_id INT NOT NULL AUTO_INCREMENT,
    product_id INT NOT NULL,
    receipt_id INT NOT NULL,
    stock_operation_id INT DEFAULT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    total_amount DECIMAL(12,2) NOT NULL DEFAULT 0.00 COMMENT 'Сумма строки по цене на момент чека',
    PRIMARY KEY (receipt_item_id, product_id),
    UNIQUE KEY uq_item_stock (stock_operation_id),
    KEY ix_item_receipt (receipt_id, product_id),
    KEY ix_item_product (product_id, receipt_id),
    CONSTRAINT chk_item_quantity CHECK (quantity > 0),
    CONSTRAINT chk_item_amount CHECK (total_amount >= 0),
    CONSTRAINT fk_item_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id),
    CONSTRAINT fk_item_product FOREIGN KEY (product_id) REFERENCES product (product_id),
    CONSTRAINT fk_item_stock FOREIGN KEY (stock_operation_id) REFERENCES stock_operation (stock_operation_id)
) ENGINE=InnoDB COMMENT='Позиция чека';

CREATE TABLE sale_return (
    sale_return_id INT NOT NULL AUTO_INCREMENT,
    receipt_id INT NOT NULL,
    employee_id INT NOT NULL,
    reason VARCHAR(255) NOT NULL,
    PRIMARY KEY (sale_return_id),
    UNIQUE KEY uq_sale_return_receipt (receipt_id),
    CONSTRAINT chk_return_reason CHECK (CHAR_LENGTH(TRIM(reason)) > 0),
    CONSTRAINT fk_return_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id),
    CONSTRAINT fk_return_employee FOREIGN KEY (employee_id) REFERENCES employee (employee_id)
) ENGINE=InnoDB COMMENT='Полный возврат покупки';

ALTER TABLE cash_operation
    ADD CONSTRAINT fk_cash_return FOREIGN KEY (refund_receipt_id) REFERENCES sale_return (receipt_id);
ALTER TABLE stock_operation
    ADD CONSTRAINT fk_stock_return FOREIGN KEY (refund_receipt_id) REFERENCES sale_return (receipt_id);

-- Бонус относится к покупателю, указанному в чеке.
CREATE TABLE bonus_operation (
    bonus_operation_id INT NOT NULL AUTO_INCREMENT,
    client_id INT NOT NULL,
    receipt_id INT NOT NULL,
    operation_type TINYINT NOT NULL COMMENT '1 — начисление, 0 — списание или сторно, 3 — восполнение дефицита',
    amount DECIMAL(12,2) NOT NULL,
    operation_date DATETIME NOT NULL,
    PRIMARY KEY (bonus_operation_id),
    UNIQUE KEY uq_bonus_receipt_type (receipt_id, operation_type),
    KEY ix_bonus_client_time (client_id, operation_date),
    CONSTRAINT chk_bonus_type CHECK (operation_type IN (0, 1, 3)),
    CONSTRAINT chk_bonus_amount CHECK (amount > 0),
    CONSTRAINT fk_bonus_receipt_client FOREIGN KEY (receipt_id, client_id) REFERENCES receipt (receipt_id, client_id)
) ENGINE=InnoDB COMMENT='Движение бонусов';

-- Журнал и реестр закрытия периода.
CREATE TABLE period_close (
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

CREATE TABLE audit_log (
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

-- В реестре сохраняются суммы до исправления. Отклонение равно расчётной сумме за вычетом учётной.
-- Для общей оплаты cash_delta равна NULL, так как доля чека в ней неизвестна.
CREATE TABLE Reestr_Prodaj_Magazinov (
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
