-- =====================================================================
-- 05_views_functions.sql : reusable reporting objects
--
-- Run AFTER 02_load_clean.sql and BEFORE 03_tests.sql and 04_analysis.sql,
-- which both read order_summary:
--   psql -d olist -v ON_ERROR_STOP=1 -f 05_views_functions.sql
-- =====================================================================

SET client_min_messages = warning;

DROP FUNCTION IF EXISTS seller_scorecard(TEXT);
DROP VIEW IF EXISTS order_summary;

-- ---------------------------------------------------------------------
-- order_summary : exactly one row per order.
-- Items, payments and reviews are each reduced to order level BEFORE the
-- join. Joining them directly would multiply rows and inflate revenue.
--
--   revenue       SUM(price), excluding freight. NULL if the order has no items.
--   review_score  the latest answered review for the order
--   delivery_days purchase to customer delivery, in days (delivered orders only)
--   is_late       delivered on a later calendar DATE than estimated. The
--                 estimate is stored as midnight, so comparing timestamps would
--                 wrongly count deliveries made on the promised day as late.
-- ---------------------------------------------------------------------
CREATE VIEW order_summary AS
WITH items AS (
    SELECT order_id,
           COUNT(*)                  AS item_count,
           COUNT(DISTINCT seller_id) AS seller_count,
           SUM(price)                AS revenue,
           SUM(freight_value)        AS freight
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
    SELECT DISTINCT ON (order_id) order_id, review_score
    FROM order_reviews
    ORDER BY order_id, review_answer_timestamp DESC, review_id
)
SELECT o.order_id,
       c.customer_unique_id,
       c.customer_state,
       o.order_status,
       o.order_purchase_timestamp                            AS purchase_ts,
       DATE_TRUNC('month', o.order_purchase_timestamp)::DATE AS purchase_month,
       COALESCE(i.item_count, 0)                             AS item_count,
       COALESCE(i.seller_count, 0)                           AS seller_count,
       i.revenue,
       i.freight,
       p.payment_value,
       p.max_installments,
       p.payment_methods,
       r.review_score,
       CASE WHEN o.order_status = 'delivered' THEN
            EXTRACT(EPOCH FROM o.order_delivered_customer_date
                             - o.order_purchase_timestamp) / 86400.0
       END                                                   AS delivery_days,
       CASE WHEN o.order_status = 'delivered' THEN
            o.order_delivered_customer_date::DATE
              > o.order_estimated_delivery_date::DATE
       END                                                   AS is_late
FROM orders o
JOIN customers c     USING (customer_id)
LEFT JOIN items i    USING (order_id)
LEFT JOIN payments p USING (order_id)
LEFT JOIN reviews r  USING (order_id);

-- ---------------------------------------------------------------------
-- seller_scorecard(seller_id) : one-row performance summary for a seller.
-- Reviews and lateness belong to the whole order, so an order shared by
-- several sellers counts for each of them.
-- Returns no row when the seller does not exist.
--
--   SELECT * FROM seller_scorecard('4a3ca9315b744ce9f8e9374361493884');
-- ---------------------------------------------------------------------
CREATE FUNCTION seller_scorecard(p_seller_id TEXT)
RETURNS TABLE (
    seller_id    TEXT,
    seller_state TEXT,
    orders       BIGINT,
    revenue      NUMERIC,
    avg_review   NUMERIC,
    late_pct     NUMERIC
)
LANGUAGE sql STABLE
AS $$
    WITH seller_orders AS (
        SELECT oi.order_id, SUM(oi.price) AS revenue
        FROM order_items oi
        WHERE oi.seller_id = p_seller_id
        GROUP BY oi.order_id
    )
    SELECT s.seller_id,
           s.seller_state::TEXT,
           COUNT(so.order_id),
           COALESCE(SUM(so.revenue), 0),
           ROUND(AVG(os.review_score), 2),
           ROUND(100.0 * AVG(os.is_late::INT), 1)
    FROM sellers s
    LEFT JOIN seller_orders so ON TRUE
    LEFT JOIN order_summary os ON os.order_id = so.order_id
    WHERE s.seller_id = p_seller_id
    GROUP BY s.seller_id, s.seller_state;
$$;
