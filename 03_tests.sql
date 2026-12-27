-- =====================================================================
-- 03_tests.sql : data-integrity tests and statistical tests
--
-- Run after 05_views_functions.sql:
--   psql -d olist -v ON_ERROR_STOP=1 -f 03_tests.sql
--
-- Part A ends with an error if any integrity test fails, so the exit code
-- can be used in automation.
-- =====================================================================

\set ON_ERROR_STOP on
SET client_min_messages = warning;
\pset footer off

DROP TABLE IF EXISTS os, test_results;
CREATE TEMP TABLE os AS SELECT * FROM order_summary;
CREATE TEMP TABLE test_results (
    id       INT GENERATED ALWAYS AS IDENTITY,
    test     TEXT,
    expected NUMERIC,
    actual   NUMERIC
);

\echo
\echo ===== A. DATA-INTEGRITY TESTS =====

-- Row counts against DATA_PROFILE.md
INSERT INTO test_results (test, expected, actual) VALUES
    ('rows: orders',         99441,   (SELECT COUNT(*) FROM orders)),
    ('rows: order_items',    112650,  (SELECT COUNT(*) FROM order_items)),
    ('rows: order_payments', 103886,  (SELECT COUNT(*) FROM order_payments)),
    ('rows: order_reviews',  99224,   (SELECT COUNT(*) FROM order_reviews)),
    ('rows: customers',      99441,   (SELECT COUNT(*) FROM customers)),
    ('rows: products',       32951,   (SELECT COUNT(*) FROM products)),
    ('rows: sellers',        3095,    (SELECT COUNT(*) FROM sellers)),
    ('rows: geolocation',    1000163, (SELECT COUNT(*) FROM geolocation));

-- Relationships and business rules
INSERT INTO test_results (test, expected, actual) VALUES
    ('orders with no items', 775,
        (SELECT COUNT(*) FROM orders o
         WHERE NOT EXISTS (SELECT 1 FROM order_items i WHERE i.order_id = o.order_id))),
    ('items whose order does not exist', 0,
        (SELECT COUNT(*) FROM order_items i
         WHERE NOT EXISTS (SELECT 1 FROM orders o WHERE o.order_id = i.order_id))),
    ('distinct customer_unique_id', 96096,
        (SELECT COUNT(DISTINCT customer_unique_id) FROM customers)),
    ('products with no category', 610,
        (SELECT COUNT(*) FROM products WHERE product_category_name IS NULL)),
    ('orders with both items and payments', 98665,
        (SELECT COUNT(*) FROM os WHERE revenue IS NOT NULL AND payment_value IS NOT NULL)),
    ('orders where payment differs from price + freight by > R$1', 249,
        (SELECT COUNT(*) FROM os WHERE ABS(payment_value - revenue - freight) > 1)),
    ('exact duplicate geolocation rows', 261831,
        (SELECT COUNT(*) FROM geolocation)
        - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM geolocation) d));

-- The view must neither drop nor multiply anything
INSERT INTO test_results (test, expected, actual) VALUES
    ('order_summary rows = orders',
        (SELECT COUNT(*) FROM orders), (SELECT COUNT(*) FROM os)),
    ('order_summary order_id is unique',
        (SELECT COUNT(*) FROM os), (SELECT COUNT(DISTINCT order_id) FROM os)),
    ('order_summary revenue = raw items',
        (SELECT SUM(price) FROM order_items), (SELECT SUM(revenue) FROM os)),
    ('order_summary freight = raw items',
        (SELECT SUM(freight_value) FROM order_items), (SELECT SUM(freight) FROM os)),
    ('order_summary payments = raw payments',
        (SELECT SUM(payment_value) FROM order_payments), (SELECT SUM(payment_value) FROM os)),
    ('negative delivery times', 0,
        (SELECT COUNT(*) FROM os WHERE delivery_days < 0));

SELECT id, test, expected, actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS result
FROM test_results ORDER BY id;

\echo
\echo --- Why do some orders have no items? (by order status)
SELECT order_status, COUNT(*) AS orders_without_items
FROM os WHERE item_count = 0
GROUP BY order_status ORDER BY 2 DESC;

\echo
\echo --- Ten largest gaps between payment and price + freight
SELECT os.order_id, os.order_status,
       revenue + freight                 AS price_plus_freight,
       payment_value,
       payment_value - revenue - freight AS difference,
       ROUND(100 * (payment_value - revenue - freight) / (revenue + freight), 1) AS diff_pct,
       max_installments,
       (SELECT STRING_AGG(DISTINCT payment_type, ', ') FROM order_payments p
        WHERE p.order_id = os.order_id) AS payment_types
FROM os
WHERE payment_value IS NOT NULL AND revenue IS NOT NULL
ORDER BY ABS(payment_value - revenue - freight) DESC, os.order_id
LIMIT 10;

\echo
\echo --- All gaps over R$1: do they come with installments?
SELECT CASE WHEN payment_value > revenue + freight THEN 'paid more' ELSE 'paid less' END AS direction,
       CASE WHEN max_installments > 1 THEN '2+ installments' ELSE '1 installment' END    AS installments,
       COUNT(*)                                         AS orders,
       ROUND(SUM(payment_value - revenue - freight), 2) AS total_difference
FROM os
WHERE ABS(payment_value - revenue - freight) > 1
GROUP BY 1, 2 ORDER BY 3 DESC;

\echo
\echo ===== B. STATISTICAL TESTS =====

\echo
\echo --- H0: mean review score is the same for late and on-time orders (Welch test)
-- With samples this large the t distribution is effectively normal, so the
-- two-sided p-value is erfc(|t| / sqrt(2)). 0 means too small to represent.
WITH s AS (
    SELECT COUNT(*) FILTER (WHERE is_late)                AS n1,
           COUNT(*) FILTER (WHERE NOT is_late)            AS n2,
           AVG(review_score) FILTER (WHERE is_late)       AS m1,
           AVG(review_score) FILTER (WHERE NOT is_late)   AS m2,
           VAR_SAMP(review_score) FILTER (WHERE is_late)     AS v1,
           VAR_SAMP(review_score) FILTER (WHERE NOT is_late) AS v2
    FROM os WHERE review_score IS NOT NULL AND is_late IS NOT NULL
),
t AS (SELECT *, ((m1 - m2) / SQRT(v1 / n1 + v2 / n2))::FLOAT8 AS t FROM s)
SELECT n1 AS late_n, n2 AS on_time_n,
       ROUND(m1, 2) AS late_mean, ROUND(m2, 2) AS on_time_mean,
       ROUND(t::NUMERIC, 1) AS welch_t,
       ERFC(ABS(t) / SQRT(2)) AS p_value,
       CASE WHEN ERFC(ABS(t) / SQRT(2)) < 0.05 THEN 'Reject H0' ELSE 'Keep H0' END AS decision
FROM t;

\echo
\echo --- H0: freight share of the order is unrelated to review score (Spearman)
-- Spearman = Pearson correlation of the ranks, with ties given their mean rank.
WITH d AS (
    SELECT freight / (revenue + freight) AS freight_share, review_score
    FROM os WHERE revenue + freight > 0 AND review_score IS NOT NULL
),
r AS (
    SELECT RANK() OVER (ORDER BY freight_share)
             + (COUNT(*) OVER (PARTITION BY freight_share) - 1) / 2.0 AS rx,
           RANK() OVER (ORDER BY review_score)
             + (COUNT(*) OVER (PARTITION BY review_score) - 1) / 2.0  AS ry
    FROM d
),
c AS (SELECT COUNT(*) AS n, CORR(rx, ry) AS rho FROM r),
z AS (SELECT *, rho * SQRT((n - 2) / (1 - rho * rho)) AS t FROM c)
SELECT n, ROUND(rho::NUMERIC, 3) AS spearman_rho, ROUND(t::NUMERIC, 1) AS t,
       ERFC(ABS(t) / SQRT(2)) AS p_value,
       CASE WHEN ERFC(ABS(t) / SQRT(2)) >= 0.05 THEN 'Keep H0'
            WHEN ABS(rho) < 0.1 THEN 'Reject H0, but the effect is negligible'
            ELSE 'Reject H0' END AS decision
FROM z;

\echo
\echo --- H0: mean delivery days are equal across customer states (one-way ANOVA)
-- PostgreSQL has no F distribution, so F is compared with the 0.1% critical
-- value for 26 and very many degrees of freedom (2.08).
WITH d AS (
    SELECT customer_state, delivery_days::FLOAT8 AS y FROM os WHERE delivery_days IS NOT NULL
),
g AS (SELECT customer_state, COUNT(*) AS n, AVG(y) AS m, VAR_SAMP(y) AS v FROM d GROUP BY 1),
a AS (
    SELECT COUNT(*) AS k, SUM(n) AS n,
           SUM(n * (m - (SELECT AVG(y) FROM d)) ^ 2) AS ss_between,
           SUM((n - 1) * v)                          AS ss_within
    FROM g
),
f AS (SELECT *, (ss_between / (k - 1)) / (ss_within / (n - k)::FLOAT8) AS f FROM a)
SELECT k AS states, n AS orders, ROUND(f::NUMERIC, 1) AS f_statistic,
       ROUND((ss_between / (ss_between + ss_within))::NUMERIC, 3) AS eta_squared,
       CASE WHEN f > 2.08 THEN 'Reject H0 (p < 0.001)' ELSE 'Not significant at 0.1%' END AS decision
FROM f;

-- Stop with an error if any integrity test failed.
DO $$
DECLARE failed INT;
BEGIN
    SELECT COUNT(*) INTO failed FROM test_results WHERE expected IS DISTINCT FROM actual;
    IF failed > 0 THEN
        RAISE EXCEPTION '% integrity test(s) failed', failed;
    END IF;
END $$;
\echo
\echo All integrity tests passed.
