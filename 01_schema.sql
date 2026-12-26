-- =====================================================================
-- 01_schema.sql : create the database and its 9 tables (MySQL 8.0)
--
-- WARNING: this drops the database "olist" and creates it again.
-- =====================================================================

DROP DATABASE IF EXISTS olist;
CREATE DATABASE olist CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
USE olist;

-- customer_id is new for every ORDER. customer_unique_id is the person.
CREATE TABLE customers (
    customer_id              VARCHAR(32) PRIMARY KEY,
    customer_unique_id       VARCHAR(32) NOT NULL,
    customer_zip_code_prefix CHAR(5)     NOT NULL,
    customer_city            VARCHAR(60) NOT NULL,
    customer_state           CHAR(2)     NOT NULL
);

CREATE TABLE orders (
    order_id                      VARCHAR(32) PRIMARY KEY,
    customer_id                   VARCHAR(32) NOT NULL,
    order_status                  VARCHAR(20) NOT NULL,
    order_purchase_timestamp      DATETIME    NOT NULL,
    order_approved_at             DATETIME,
    order_delivered_carrier_date  DATETIME,
    order_delivered_customer_date DATETIME,
    order_estimated_delivery_date DATETIME    NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
);

CREATE TABLE category_translation (
    product_category_name         VARCHAR(60) PRIMARY KEY,
    product_category_name_english VARCHAR(60) NOT NULL
);

-- "lenght" is misspelt in the source file. 02_load_clean.sql corrects it.
CREATE TABLE products (
    product_id                 VARCHAR(32) PRIMARY KEY,
    product_category_name      VARCHAR(60),
    product_name_lenght        INT,
    product_description_lenght INT,
    product_photos_qty         INT,
    product_weight_g           INT,
    product_length_cm          INT,
    product_height_cm          INT,
    product_width_cm           INT,
    FOREIGN KEY (product_category_name) REFERENCES category_translation (product_category_name)
);

CREATE TABLE sellers (
    seller_id              VARCHAR(32) PRIMARY KEY,
    seller_zip_code_prefix CHAR(5)     NOT NULL,
    seller_city            VARCHAR(60) NOT NULL,
    seller_state           CHAR(2)     NOT NULL
);

CREATE TABLE order_items (
    order_id            VARCHAR(32)    NOT NULL,
    order_item_id       INT            NOT NULL,
    product_id          VARCHAR(32)    NOT NULL,
    seller_id           VARCHAR(32)    NOT NULL,
    shipping_limit_date DATETIME       NOT NULL,
    price               DECIMAL(10, 2) NOT NULL,
    freight_value       DECIMAL(10, 2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    FOREIGN KEY (order_id)   REFERENCES orders (order_id),
    FOREIGN KEY (product_id) REFERENCES products (product_id),
    FOREIGN KEY (seller_id)  REFERENCES sellers (seller_id)
);

CREATE TABLE order_payments (
    order_id             VARCHAR(32)    NOT NULL,
    payment_sequential   INT            NOT NULL,
    payment_type         VARCHAR(20)    NOT NULL,
    payment_installments INT            NOT NULL,
    payment_value        DECIMAL(10, 2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

-- The same review_id can appear on several orders, so the key uses both columns.
CREATE TABLE order_reviews (
    review_id               VARCHAR(32) NOT NULL,
    order_id                VARCHAR(32) NOT NULL,
    review_score            INT         NOT NULL,
    review_comment_title    VARCHAR(100),
    review_comment_message  TEXT,
    review_creation_date    DATETIME    NOT NULL,
    review_answer_timestamp DATETIME    NOT NULL,
    PRIMARY KEY (review_id, order_id),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

-- Many rows per zip code, including exact duplicates, so there is no key.
CREATE TABLE geolocation (
    geolocation_zip_code_prefix CHAR(5)     NOT NULL,
    geolocation_lat             DOUBLE      NOT NULL,
    geolocation_lng             DOUBLE      NOT NULL,
    geolocation_city            VARCHAR(60) NOT NULL,
    geolocation_state           CHAR(2)     NOT NULL
);
