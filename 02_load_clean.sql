-- =====================================================================
-- 02_load_clean.sql : load the CSV files, clean them, add keys and indexes
--
-- Run from the repository root, straight after 01_schema.sql:
--   psql -d olist -v ON_ERROR_STOP=1 -f 02_load_clean.sql
--
-- Needs gzip on the PATH for the geolocation file (on Windows it ships with
-- Git, in Git\usr\bin).
-- =====================================================================

SET client_min_messages = warning;
SET client_encoding = 'UTF8';

BEGIN;

-- ---------- 1. Load ---------------------------------------------------
-- ISO text is parsed straight into the TIMESTAMP columns.
\copy customers            FROM 'data/olist_customers_dataset.csv'            CSV HEADER
\copy orders               FROM 'data/olist_orders_dataset.csv'               CSV HEADER
\copy category_translation FROM 'data/product_category_name_translation.csv'  CSV HEADER
\copy products             FROM 'data/olist_products_dataset.csv'             CSV HEADER
\copy sellers              FROM 'data/olist_sellers_dataset.csv'              CSV HEADER
\copy order_items          FROM 'data/olist_order_items_dataset.csv'          CSV HEADER
\copy order_payments       FROM 'data/olist_order_payments_dataset.csv'       CSV HEADER
\copy order_reviews        FROM 'data/olist_order_reviews_dataset.csv'        CSV HEADER
\copy geolocation FROM PROGRAM 'gzip -dc data/olist_geolocation_dataset.csv.gz' CSV HEADER

-- ---------- 2. Clean --------------------------------------------------
-- Zip prefixes are 5 digits. Restore any leading zeros lost in the export.
UPDATE customers SET customer_zip_code_prefix = LPAD(customer_zip_code_prefix, 5, '0')
WHERE LENGTH(customer_zip_code_prefix) < 5;
UPDATE sellers SET seller_zip_code_prefix = LPAD(seller_zip_code_prefix, 5, '0')
WHERE LENGTH(seller_zip_code_prefix) < 5;

-- Fix the misspelt names, and store whole numbers as integers.
ALTER TABLE products RENAME COLUMN product_name_lenght        TO product_name_length;
ALTER TABLE products RENAME COLUMN product_description_lenght TO product_description_length;
ALTER TABLE products
    ALTER COLUMN product_name_length        TYPE INTEGER,
    ALTER COLUMN product_description_length TYPE INTEGER,
    ALTER COLUMN product_photos_qty         TYPE INTEGER,
    ALTER COLUMN product_weight_g           TYPE INTEGER,
    ALTER COLUMN product_length_cm          TYPE INTEGER,
    ALTER COLUMN product_height_cm          TYPE INTEGER,
    ALTER COLUMN product_width_cm           TYPE INTEGER;

-- Two categories used by products are missing from the translation file.
-- Without these rows their products would be reported as 'unknown'.
INSERT INTO category_translation VALUES
    ('pc_gamer', 'pc_gamer'),
    ('portateis_cozinha_e_preparadores_de_alimentos',
     'portable_kitchen_and_food_preparators')
ON CONFLICT DO NOTHING;

-- One averaged coordinate per zip prefix. DISTINCT first, so exact duplicate
-- rows do not weight the average. The bounding box removes points that fall
-- outside Brazil.
CREATE TABLE geo_zip AS
SELECT LPAD(geolocation_zip_code_prefix, 5, '0') AS zip_code_prefix,
       AVG(geolocation_lat)                      AS lat,
       AVG(geolocation_lng)                      AS lng,
       COUNT(*)                                  AS distinct_points
FROM (SELECT DISTINCT * FROM geolocation) AS g
WHERE geolocation_lat BETWEEN -34 AND 5.5
  AND geolocation_lng BETWEEN -74 AND -34
GROUP BY 1;
ALTER TABLE geo_zip ADD PRIMARY KEY (zip_code_prefix);

-- ---------- 3. Foreign keys -------------------------------------------
ALTER TABLE orders ADD FOREIGN KEY (customer_id) REFERENCES customers;
ALTER TABLE products ADD FOREIGN KEY (product_category_name) REFERENCES category_translation;
ALTER TABLE order_items
    ADD FOREIGN KEY (order_id)   REFERENCES orders,
    ADD FOREIGN KEY (product_id) REFERENCES products,
    ADD FOREIGN KEY (seller_id)  REFERENCES sellers;
ALTER TABLE order_payments ADD FOREIGN KEY (order_id) REFERENCES orders;
ALTER TABLE order_reviews  ADD FOREIGN KEY (order_id) REFERENCES orders;

-- ---------- 4. Indexes ------------------------------------------------
-- order_items(order_id) and order_payments(order_id) are already covered by
-- their primary keys, whose first column is order_id.
CREATE INDEX idx_order_items_product ON order_items (product_id);
CREATE INDEX idx_order_items_seller  ON order_items (seller_id);
CREATE INDEX idx_orders_customer     ON orders (customer_id);
CREATE INDEX idx_orders_purchase_ts  ON orders (order_purchase_timestamp);
CREATE INDEX idx_order_reviews_order ON order_reviews (order_id);
CREATE INDEX idx_customers_unique    ON customers (customer_unique_id);

COMMIT;

ANALYZE;

-- ---------- 5. Rows loaded --------------------------------------------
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
