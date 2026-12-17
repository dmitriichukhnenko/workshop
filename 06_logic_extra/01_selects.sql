SET NAMES utf8mb4;
USE IST04_Project;

-- Q1. Контакты клиента. Несколько телефонов и адресов остаются в одной строке.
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
WITH sales_by_receipt AS (
    SELECT r.shop_id, r.receipt_id, r.total_amount, SUM(i.quantity) AS units
    FROM receipt r JOIN receipt_item i ON i.receipt_id = r.receipt_id
    LEFT JOIN sale_return sr ON sr.receipt_id = r.receipt_id
    GROUP BY r.shop_id, r.receipt_id, r.total_amount
    HAVING COUNT(sr.receipt_id) = 0
), totals AS (
    SELECT s.shop_id, s.name, s.apartment_id, COUNT(b.receipt_id) AS checks_sold,
           COALESCE(SUM(b.units), 0) AS units, COALESCE(SUM(b.total_amount), 0) AS revenue
    FROM shop s
    LEFT JOIN sales_by_receipt b ON b.shop_id = s.shop_id
    GROUP BY s.shop_id, s.name, s.apartment_id
), ranked AS (
    SELECT t.*, SUM(revenue) OVER () AS network_sales, RANK() OVER (ORDER BY revenue DESC) AS place
    FROM totals t
)
SELECT s.name AS `Магазин`,
       CONCAT_WS(', ', rg.name, NULLIF(n.name, rg.name), st.name,
                 CONCAT('д. ', h.number), CONCAT('пом. ', a.number)) AS `Адрес`,
       checks_sold AS `Количество чеков`, units AS `Продано единиц товара`,
       revenue AS `Выручка магазина`,
       COALESCE(ROUND(revenue / NULLIF(checks_sold, 0), 2), 0.00) AS `Средний чек`,
       network_sales AS `Общая выручка сети`,
       COALESCE(ROUND(100 * revenue / NULLIF(network_sales, 0), 2), 0.00) AS `Доля в выручке, %`,
       place AS `Место в рейтинге`,
       CASE WHEN place <= 3 THEN 'Топ-3 лидера' WHEN place <= 10 THEN 'Средний уровень'
            ELSE 'Низкий рейтинг' END AS `Категория магазина`
FROM ranked s
JOIN apartment a ON a.apartment_id = s.apartment_id
JOIN house h ON h.house_id = a.house_id
JOIN street st ON st.street_id = h.street_id
JOIN settlement n ON n.settlement_id = st.settlement_id
JOIN region rg ON rg.region_id = n.region_id
ORDER BY revenue DESC, s.shop_id;

-- Q3. Продажи, остатки и поставщиков считаем отдельно, чтобы связи не умножали суммы.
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
ORDER BY `Статус наличия`, `Остаток на складе`, `Общая выручка` DESC, p.name, p.product_id;
