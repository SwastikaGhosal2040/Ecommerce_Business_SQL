-- =====================================================================
-- 05_views_functions.sql : reusable views and function (MySQL 8.0)
--
-- Run AFTER 02_load_clean.sql and BEFORE 03_tests.sql and 04_analysis.sql,
-- because both of them use these views.
-- =====================================================================

USE olist;

-- ---------------------------------------------------------------------
-- order_summary : exactly one row per order.
-- Items, payments and reviews are each reduced to one row per order BEFORE
-- the join. Joining them directly would repeat rows and inflate revenue.
--
--   revenue       total item price, without freight (NULL if no items)
--   review_score  the latest review of the order
--   delivery_days days from purchase to delivery (delivered orders only)
--   is_late       1 if delivered on a later DATE than estimated, otherwise 0
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW order_summary AS
WITH items AS (
    SELECT order_id,
           COUNT(*)           AS item_count,
           SUM(price)         AS revenue,
           SUM(freight_value) AS freight
    FROM order_items
    GROUP BY order_id
),
payments AS (
    SELECT order_id,
           SUM(payment_value)           AS payment_value,
           MAX(payment_installments)    AS max_installments,
           COUNT(DISTINCT payment_type) AS payment_methods
    FROM order_payments
    GROUP BY order_id
),
reviews AS (
    SELECT order_id, review_score,
           ROW_NUMBER() OVER (PARTITION BY order_id
                              ORDER BY review_answer_timestamp DESC, review_id) AS row_num
    FROM order_reviews
)
SELECT o.order_id,
       c.customer_unique_id,
       c.customer_state,
       o.order_status,
       o.order_purchase_timestamp                                   AS purchase_ts,
       CAST(DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m-01') AS DATE) AS purchase_month,
       COALESCE(i.item_count, 0)                                    AS item_count,
       i.revenue,
       i.freight,
       p.payment_value,
       p.max_installments,
       p.payment_methods,
       r.review_score,
       CASE WHEN o.order_status = 'delivered'
            THEN TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date) / 86400
       END                                                          AS delivery_days,
       CASE WHEN o.order_status = 'delivered'
            THEN DATE(o.order_delivered_customer_date) > DATE(o.order_estimated_delivery_date)
       END                                                          AS is_late
FROM orders o
JOIN customers c     ON c.customer_id = o.customer_id
LEFT JOIN items i    ON i.order_id = o.order_id
LEFT JOIN payments p ON p.order_id = o.order_id
LEFT JOIN reviews r  ON r.order_id = o.order_id AND r.row_num = 1;

-- ---------------------------------------------------------------------
-- seller_scorecard : one row per seller.
-- An order shared by several sellers counts for each of them.
--
--   SELECT * FROM seller_scorecard
--   WHERE seller_id = '4a3ca9315b744ce9f8e9374361493884';
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW seller_scorecard AS
WITH seller_orders AS (
    SELECT seller_id, order_id, SUM(price) AS revenue
    FROM order_items
    GROUP BY seller_id, order_id
)
SELECT s.seller_id,
       s.seller_state,
       COUNT(*)                        AS orders,
       SUM(so.revenue)                 AS revenue,
       ROUND(AVG(os.review_score), 2)  AS avg_review,
       ROUND(100 * AVG(os.is_late), 1) AS late_pct
FROM sellers s
JOIN seller_orders so ON so.seller_id = s.seller_id
JOIN order_summary os ON os.order_id = so.order_id
GROUP BY s.seller_id, s.seller_state;

-- ---------------------------------------------------------------------
-- seller_scorecard(seller_id) : the same scorecard for ONE seller.
-- A MySQL function returns a single value, so the four measures are returned
-- together as one JSON object. The result is NULL if the seller is not found.
-- MySQL allows a view and a function to have the same name.
--
--   SELECT seller_scorecard('4a3ca9315b744ce9f8e9374361493884');
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS seller_scorecard;

CREATE FUNCTION seller_scorecard(p_seller_id VARCHAR(32))
RETURNS JSON
READS SQL DATA
RETURN (
    SELECT JSON_OBJECT('orders',     orders,
                       'revenue',    revenue,
                       'avg_review', avg_review,
                       'late_pct',   late_pct)
    FROM seller_scorecard
    WHERE seller_id = p_seller_id
);
