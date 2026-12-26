-- =====================================================================
-- 03_tests.sql : data-integrity tests and statistical tests (MySQL 8.0)
--
-- Run after 05_views_functions.sql. Every row of part A should say PASS.
-- =====================================================================

USE olist;

-- ===== A. DATA-INTEGRITY TESTS =======================================
-- "totals" reads the view once and keeps every number the tests need.
WITH totals AS (
    SELECT COUNT(*)                 AS all_orders,
           COUNT(DISTINCT order_id) AS unique_orders,
           SUM(revenue)             AS revenue,
           SUM(freight)             AS freight,
           SUM(payment_value)       AS payments,
           SUM(CASE WHEN revenue IS NOT NULL AND payment_value IS NOT NULL THEN 1 ELSE 0 END) AS paid_with_items,
           SUM(CASE WHEN ABS(payment_value - revenue - freight) > 1 THEN 1 ELSE 0 END)        AS payment_gaps,
           SUM(CASE WHEN delivery_days < 0 THEN 1 ELSE 0 END)                                 AS negative_days
    FROM order_summary
),
tests AS (
    SELECT 1 AS id, 'rows: orders' AS test, 99441 AS expected, (SELECT COUNT(*) FROM orders) AS actual
    UNION ALL SELECT 2, 'rows: order_items',    112650,  (SELECT COUNT(*) FROM order_items)
    UNION ALL SELECT 3, 'rows: order_payments', 103886,  (SELECT COUNT(*) FROM order_payments)
    UNION ALL SELECT 4, 'rows: order_reviews',  99224,   (SELECT COUNT(*) FROM order_reviews)
    UNION ALL SELECT 5, 'rows: customers',      99441,   (SELECT COUNT(*) FROM customers)
    UNION ALL SELECT 6, 'rows: products',       32951,   (SELECT COUNT(*) FROM products)
    UNION ALL SELECT 7, 'rows: sellers',        3095,    (SELECT COUNT(*) FROM sellers)
    UNION ALL SELECT 8, 'rows: geolocation',    1000163, (SELECT COUNT(*) FROM geolocation)

    -- Relationships and business rules
    UNION ALL SELECT 9, 'orders with no items', 775,
        (SELECT COUNT(*) FROM orders o
         LEFT JOIN order_items i ON i.order_id = o.order_id WHERE i.order_id IS NULL)
    UNION ALL SELECT 10, 'items whose order does not exist', 0,
        (SELECT COUNT(*) FROM order_items i
         LEFT JOIN orders o ON o.order_id = i.order_id WHERE o.order_id IS NULL)
    UNION ALL SELECT 11, 'distinct customer_unique_id', 96096,
        (SELECT COUNT(DISTINCT customer_unique_id) FROM customers)
    UNION ALL SELECT 12, 'products with no category', 610,
        (SELECT COUNT(*) FROM products WHERE product_category_name IS NULL)
    UNION ALL SELECT 13, 'orders with both items and payments', 98665,
        (SELECT paid_with_items FROM totals)
    UNION ALL SELECT 14, 'payment differs from price + freight by more than R$1', 249,
        (SELECT payment_gaps FROM totals)

    -- The view must not lose or repeat anything
    UNION ALL SELECT 15, 'order_summary rows = orders',
        (SELECT COUNT(*) FROM orders), (SELECT all_orders FROM totals)
    UNION ALL SELECT 16, 'order_summary order_id is unique',
        (SELECT COUNT(*) FROM orders), (SELECT unique_orders FROM totals)
    UNION ALL SELECT 17, 'order_summary revenue = raw items',
        (SELECT SUM(price) FROM order_items), (SELECT revenue FROM totals)
    UNION ALL SELECT 18, 'order_summary freight = raw items',
        (SELECT SUM(freight_value) FROM order_items), (SELECT freight FROM totals)
    UNION ALL SELECT 19, 'order_summary payments = raw payments',
        (SELECT SUM(payment_value) FROM order_payments), (SELECT payments FROM totals)
    UNION ALL SELECT 20, 'negative delivery times', 0,
        (SELECT negative_days FROM totals)
)
SELECT id, test, expected, actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS result
FROM tests
ORDER BY id;

-- Test 21 is separate because it reads a million rows.
SELECT 21 AS id, 'exact duplicate geolocation rows' AS test, 261831 AS expected,
       all_rows - unique_rows AS actual,
       CASE WHEN all_rows - unique_rows = 261831 THEN 'PASS' ELSE 'FAIL' END AS result
FROM (SELECT COUNT(*) AS all_rows FROM geolocation) AS a
CROSS JOIN (SELECT COUNT(*) AS unique_rows FROM (SELECT DISTINCT * FROM geolocation) AS d) AS b;

-- Why do some orders have no items?
SELECT order_status, COUNT(*) AS orders_without_items
FROM order_summary
WHERE item_count = 0
GROUP BY order_status
ORDER BY orders_without_items DESC;

-- The 10 largest gaps between payment and price + freight
SELECT order_id, order_status,
       revenue + freight                 AS price_plus_freight,
       payment_value,
       payment_value - revenue - freight AS difference,
       max_installments
FROM order_summary
WHERE revenue IS NOT NULL AND payment_value IS NOT NULL
ORDER BY ABS(payment_value - revenue - freight) DESC, order_id
LIMIT 10;

-- Do the gaps over R$1 come with installments?
SELECT CASE WHEN payment_value > revenue + freight THEN 'paid more' ELSE 'paid less' END AS direction,
       CASE WHEN max_installments > 1 THEN '2+ installments' ELSE '1 installment' END    AS installments,
       COUNT(*)                               AS orders,
       SUM(payment_value - revenue - freight) AS total_difference
FROM order_summary
WHERE ABS(payment_value - revenue - freight) > 1
GROUP BY direction, installments
ORDER BY orders DESC;

-- ===== B. STATISTICAL TESTS ==========================================
-- Each test statistic is compared with its critical value for p = 0.001.
-- A larger statistic means p < 0.001, so H0 is rejected.

-- H0: late and on-time orders have the same average review (Welch t-test)
WITH s AS (
    SELECT SUM(is_late = 1) AS n1,
           SUM(is_late = 0) AS n2,
           AVG(CASE WHEN is_late = 1 THEN review_score END)      AS mean1,
           AVG(CASE WHEN is_late = 0 THEN review_score END)      AS mean2,
           VAR_SAMP(CASE WHEN is_late = 1 THEN review_score END) AS var1,
           VAR_SAMP(CASE WHEN is_late = 0 THEN review_score END) AS var2
    FROM order_summary
    WHERE review_score IS NOT NULL AND is_late IS NOT NULL
)
SELECT n1 AS late_orders, n2 AS on_time_orders,
       ROUND(mean1, 2) AS late_mean, ROUND(mean2, 2) AS on_time_mean,
       ROUND((mean1 - mean2) / SQRT(var1 / n1 + var2 / n2), 1) AS welch_t,
       CASE WHEN ABS((mean1 - mean2) / SQRT(var1 / n1 + var2 / n2)) > 3.29
            THEN 'Reject H0 (p < 0.001)' ELSE 'Not significant' END AS decision
FROM s;

-- H0: freight share is unrelated to review score (Spearman correlation)
-- Spearman is the ordinary correlation of the ranks. Tied values share the
-- average of their ranks.
WITH d AS (
    SELECT CAST(freight AS DOUBLE) / (revenue + freight) AS freight_share, review_score
    FROM order_summary
    WHERE revenue + freight > 0 AND review_score IS NOT NULL
),
r AS (
    SELECT CAST(RANK() OVER (ORDER BY freight_share) AS DOUBLE)
             + (COUNT(*) OVER (PARTITION BY freight_share) - 1) / 2 AS x,
           CAST(RANK() OVER (ORDER BY review_score) AS DOUBLE)
             + (COUNT(*) OVER (PARTITION BY review_score) - 1) / 2  AS y
    FROM d
),
c AS (
    SELECT COUNT(*) AS n,
           (AVG(x * y) - AVG(x) * AVG(y)) / (STDDEV_POP(x) * STDDEV_POP(y)) AS rho
    FROM r
)
SELECT n, ROUND(rho, 3) AS spearman_rho,
       ROUND(rho * SQRT((n - 2) / (1 - rho * rho)), 1) AS t_value,
       CASE WHEN ABS(rho * SQRT((n - 2) / (1 - rho * rho))) <= 3.29 THEN 'Not significant'
            WHEN ABS(rho) < 0.1 THEN 'Reject H0 (p < 0.001), but the effect is negligible'
            ELSE 'Reject H0 (p < 0.001)' END AS decision
FROM c;

-- H0: average delivery days are equal in all states (one-way ANOVA)
WITH state_stats AS (
    SELECT customer_state,
           COUNT(*)                AS n,
           AVG(delivery_days)      AS mean_days,
           VAR_SAMP(delivery_days) AS var_days
    FROM order_summary
    WHERE delivery_days IS NOT NULL
    GROUP BY customer_state
),
overall AS (
    SELECT AVG(delivery_days) AS grand_mean FROM order_summary
),
sums AS (
    SELECT COUNT(*) AS k,
           SUM(n)   AS total_n,
           SUM(n * POWER(mean_days - grand_mean, 2)) AS ss_between,
           SUM((n - 1) * var_days)                   AS ss_within
    FROM state_stats CROSS JOIN overall
)
SELECT k AS states, total_n AS orders,
       ROUND((ss_between / (k - 1)) / (ss_within / (total_n - k)), 1) AS f_statistic,
       ROUND(ss_between / (ss_between + ss_within), 3)                AS eta_squared,
       CASE WHEN (ss_between / (k - 1)) / (ss_within / (total_n - k)) > 2.08
            THEN 'Reject H0 (p < 0.001)' ELSE 'Not significant' END   AS decision
FROM sums;
