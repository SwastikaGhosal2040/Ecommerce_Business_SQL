-- =====================================================================
-- 02_load_clean.sql : load the CSV files and clean the data (MySQL 8.0)
--
-- Before running:
--   1. Unzip data/olist_geolocation_dataset.csv.gz in the data folder.
--   2. Allow local files (see "How to run" in README.md).
--
-- How the loading works:
--   IGNORE 1 LINES      skips the header row
--   NULLIF(@x, '')      stores an empty value as NULL
--   REPLACE(.., '\r')   removes the Windows line ending from the last column
--   LPAD(.., 5, '0')    restores a leading zero in a zip code
-- Parent tables load first, because the foreign keys check them.
-- =====================================================================

USE olist;

-- ---------- 1. Load ---------------------------------------------------
LOAD DATA LOCAL INFILE 'data/olist_customers_dataset.csv' INTO TABLE customers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, customer_unique_id, @zip, customer_city, @state)
SET customer_zip_code_prefix = LPAD(@zip, 5, '0'),
    customer_state = REPLACE(@state, '\r', '');

LOAD DATA LOCAL INFILE 'data/olist_orders_dataset.csv' INTO TABLE orders
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, customer_id, order_status, order_purchase_timestamp,
 @approved, @carrier, @delivered, @estimated)
SET order_approved_at             = NULLIF(@approved, ''),
    order_delivered_carrier_date  = NULLIF(@carrier, ''),
    order_delivered_customer_date = NULLIF(@delivered, ''),
    order_estimated_delivery_date = REPLACE(@estimated, '\r', '');

LOAD DATA LOCAL INFILE 'data/product_category_name_translation.csv' INTO TABLE category_translation
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(product_category_name, @english)
SET product_category_name_english = REPLACE(@english, '\r', '');

-- Two categories used by products are missing from the translation file.
INSERT INTO category_translation (product_category_name, product_category_name_english)
VALUES ('pc_gamer', 'pc_gamer'),
       ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparators');

LOAD DATA LOCAL INFILE 'data/olist_products_dataset.csv' INTO TABLE products
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(product_id, @category, @name_len, @desc_len, @photos, @weight, @length, @height, @width)
SET product_category_name      = NULLIF(@category, ''),
    product_name_lenght        = NULLIF(@name_len, ''),
    product_description_lenght = NULLIF(@desc_len, ''),
    product_photos_qty         = NULLIF(@photos, ''),
    product_weight_g           = NULLIF(@weight, ''),
    product_length_cm          = NULLIF(@length, ''),
    product_height_cm          = NULLIF(@height, ''),
    product_width_cm           = NULLIF(REPLACE(@width, '\r', ''), '');

LOAD DATA LOCAL INFILE 'data/olist_sellers_dataset.csv' INTO TABLE sellers
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(seller_id, @zip, seller_city, @state)
SET seller_zip_code_prefix = LPAD(@zip, 5, '0'),
    seller_state = REPLACE(@state, '\r', '');

LOAD DATA LOCAL INFILE 'data/olist_order_items_dataset.csv' INTO TABLE order_items
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, @freight)
SET freight_value = REPLACE(@freight, '\r', '');

LOAD DATA LOCAL INFILE 'data/olist_order_payments_dataset.csv' INTO TABLE order_payments
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, payment_sequential, payment_type, payment_installments, @value)
SET payment_value = REPLACE(@value, '\r', '');

LOAD DATA LOCAL INFILE 'data/olist_order_reviews_dataset.csv' INTO TABLE order_reviews
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(review_id, order_id, review_score, @title, @message, review_creation_date, @answered)
SET review_comment_title    = NULLIF(@title, ''),
    review_comment_message  = NULLIF(@message, ''),
    review_answer_timestamp = REPLACE(@answered, '\r', '');

LOAD DATA LOCAL INFILE 'data/olist_geolocation_dataset.csv' INTO TABLE geolocation
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '' LINES TERMINATED BY '\n'
IGNORE 1 LINES
(@zip, geolocation_lat, geolocation_lng, geolocation_city, @state)
SET geolocation_zip_code_prefix = LPAD(@zip, 5, '0'),
    geolocation_state = REPLACE(@state, '\r', '');

-- ---------- 2. Clean --------------------------------------------------
-- Correct the misspelt column names.
ALTER TABLE products RENAME COLUMN product_name_lenght TO product_name_length;
ALTER TABLE products RENAME COLUMN product_description_lenght TO product_description_length;

-- One average location per zip code. DISTINCT removes exact duplicates, and
-- the WHERE clause removes points that fall outside Brazil.
CREATE TABLE geo_zip AS
SELECT geolocation_zip_code_prefix AS zip_code_prefix,
       AVG(geolocation_lat)        AS lat,
       AVG(geolocation_lng)        AS lng
FROM (SELECT DISTINCT * FROM geolocation) AS g
WHERE geolocation_lat BETWEEN -34 AND 5.5
  AND geolocation_lng BETWEEN -74 AND -34
GROUP BY geolocation_zip_code_prefix;

ALTER TABLE geo_zip ADD PRIMARY KEY (zip_code_prefix);

-- ---------- 3. Indexes ------------------------------------------------
-- MySQL already indexes every primary key and foreign key, which covers
-- order_items (order_id, product_id, seller_id) and orders (customer_id).
CREATE INDEX idx_orders_purchase  ON orders (order_purchase_timestamp);
CREATE INDEX idx_customers_unique ON customers (customer_unique_id);

-- ---------- 4. Rows loaded --------------------------------------------
SELECT 'orders' AS table_name, COUNT(*) AS row_count FROM orders
UNION ALL SELECT 'order_items',          COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments',       COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews',        COUNT(*) FROM order_reviews
UNION ALL SELECT 'customers',            COUNT(*) FROM customers
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'sellers',              COUNT(*) FROM sellers
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation
UNION ALL SELECT 'geolocation',          COUNT(*) FROM geolocation
UNION ALL SELECT 'geo_zip',              COUNT(*) FROM geo_zip;
