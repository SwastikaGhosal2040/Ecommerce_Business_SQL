-- =====================================================================
-- 04_analysis.sql : 25 business questions
--
-- Run after 05_views_functions.sql:
--   psql -d olist -v ON_ERROR_STOP=1 -f 04_analysis.sql
--
-- Definitions used throughout
--   Revenue  = SUM(price), without freight, for every order that has items,
--              whatever its status. Amounts are in Brazilian reais (R$).
--   Customer = customer_unique_id (a person), never customer_id (one order).
--   Late     = delivered on a later date than estimated.
--   The data is only complete from Jan 2017 to Aug 2018.
-- =====================================================================

SET client_min_messages = warning;
\pset footer off

-- One materialised copy of the view, so it is not recomputed 25 times.
DROP TABLE IF EXISTS os;
CREATE TEMP TABLE os AS SELECT * FROM order_summary;
CREATE INDEX ON os (order_id);
ANALYZE os;

\echo
\echo ===== SALES =====
\echo
\echo Q1. What are the headline numbers?
SELECT COUNT(*)                                             AS orders,
       COUNT(DISTINCT customer_unique_id)                   AS customers,
       SUM(revenue)                                         AS revenue,
       SUM(freight)                                         AS freight,
       ROUND(AVG(revenue), 2)                               AS aov,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY revenue) AS median_order,
       ROUND(AVG(review_score), 2)                          AS avg_review
FROM os;

\echo
\echo Q2. How do revenue, orders and AOV move month by month?
WITH m AS (
    SELECT purchase_month, COUNT(*) AS orders, SUM(revenue) AS revenue, AVG(revenue) AS aov
    FROM os
    WHERE purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY 1
)
SELECT TO_CHAR(purchase_month, 'YYYY-MM') AS month, orders, revenue, ROUND(aov, 2) AS aov,
       ROUND(100 * (revenue / LAG(revenue) OVER w - 1), 1)       AS revenue_mom_pct,
       ROUND(100 * (orders::NUMERIC / LAG(orders) OVER w - 1), 1) AS orders_mom_pct
FROM m WINDOW w AS (ORDER BY purchase_month)
ORDER BY purchase_month;

\echo
\echo Q3. How does Jan-Aug 2018 compare with Jan-Aug 2017?
WITH y AS (
    SELECT EXTRACT(YEAR FROM purchase_ts)::INT AS year, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM os
    WHERE EXTRACT(MONTH FROM purchase_ts) <= 8 AND purchase_ts >= '2017-01-01'
    GROUP BY 1
)
SELECT year, orders, revenue,
       ROUND(orders::NUMERIC / LAG(orders) OVER (ORDER BY year), 2) AS orders_multiple,
       ROUND(revenue / LAG(revenue) OVER (ORDER BY year), 2)        AS revenue_multiple
FROM y ORDER BY year;

\echo
\echo Q4. Which 10 categories earn the most revenue?
SELECT RANK() OVER (ORDER BY SUM(i.price) DESC)                  AS rank,
       COALESCE(t.product_category_name_english, 'unknown')      AS category,
       SUM(i.price)                                              AS revenue,
       COUNT(*)                                                  AS units,
       ROUND(AVG(i.price), 2)                                    AS avg_price,
       ROUND(100 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 1)  AS revenue_pct
FROM order_items i
JOIN products p USING (product_id)
LEFT JOIN category_translation t USING (product_category_name)
GROUP BY 2 ORDER BY revenue DESC LIMIT 10;

\echo
\echo Q5. Which 10 categories sell the most units?
SELECT RANK() OVER (ORDER BY COUNT(*) DESC)                 AS rank,
       COALESCE(t.product_category_name_english, 'unknown') AS category,
       COUNT(*)                                             AS units,
       SUM(i.price)                                         AS revenue
FROM order_items i
JOIN products p USING (product_id)
LEFT JOIN category_translation t USING (product_category_name)
GROUP BY 2 ORDER BY units DESC LIMIT 10;

\echo
\echo Q6. Which customer states bring in the revenue?
SELECT customer_state, COUNT(*) AS orders, SUM(revenue) AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_pct,
       ROUND(100 * SUM(SUM(revenue)) OVER (ORDER BY SUM(revenue) DESC)
                 / SUM(SUM(revenue)) OVER (), 1)                AS cumulative_pct,
       ROUND(AVG(revenue), 2)                                   AS aov
FROM os GROUP BY 1 ORDER BY revenue DESC NULLS LAST;

\echo
\echo Q7. Where do goods flow? Revenue in R$ thousand, seller state (rows) to customer state
SELECT s.seller_state AS from_state,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state = 'SP') / 1000, 1) AS to_sp,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state = 'RJ') / 1000, 1) AS to_rj,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state = 'MG') / 1000, 1) AS to_mg,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state = 'RS') / 1000, 1) AS to_rs,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state = 'PR') / 1000, 1) AS to_pr,
       ROUND(SUM(i.price) FILTER (WHERE os.customer_state NOT IN ('SP','RJ','MG','RS','PR')) / 1000, 1) AS to_other,
       ROUND(SUM(i.price) / 1000, 1)                                         AS total,
       ROUND(100 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 1)              AS pct_of_all
FROM order_items i
JOIN sellers s USING (seller_id)
JOIN os USING (order_id)
GROUP BY 1 ORDER BY total DESC LIMIT 8;

\echo
\echo Q8. How big was Black Friday (24 Nov 2017) against a normal week?
-- Normal week = average of the 8 full weeks (Mon-Sun) before Black Friday week.
WITH w AS (
    SELECT DATE_TRUNC('week', purchase_ts)::DATE AS week, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM os
    WHERE purchase_ts >= '2017-09-25' AND purchase_ts < '2017-11-27'
    GROUP BY 1
),
x AS (
    SELECT MAX(orders)  FILTER (WHERE week = '2017-11-20') AS bf_orders,
           AVG(orders)  FILTER (WHERE week < '2017-11-20') AS normal_orders,
           MAX(revenue) FILTER (WHERE week = '2017-11-20') AS bf_revenue,
           AVG(revenue) FILTER (WHERE week < '2017-11-20') AS normal_revenue
    FROM w
)
SELECT bf_orders, ROUND(normal_orders) AS normal_orders,
       ROUND(bf_orders / normal_orders, 2) AS orders_multiple,
       bf_revenue, ROUND(normal_revenue, 2) AS normal_revenue,
       ROUND(bf_revenue / normal_revenue, 2) AS revenue_multiple,
       (SELECT COUNT(*) FROM os WHERE purchase_ts::DATE = '2017-11-24') AS orders_on_the_day
FROM x;

\echo
\echo ===== CUSTOMERS =====
\echo
\echo Q9. How many customers each month are new, and how many are returning?
WITH c AS (
    SELECT customer_unique_id, purchase_month,
           DATE_TRUNC('month', MIN(purchase_ts) OVER (PARTITION BY customer_unique_id))::DATE AS first_month
    FROM os
)
SELECT TO_CHAR(purchase_month, 'YYYY-MM') AS month,
       COUNT(DISTINCT customer_unique_id) FILTER (WHERE purchase_month = first_month) AS new_customers,
       COUNT(DISTINCT customer_unique_id) FILTER (WHERE purchase_month > first_month) AS returning_customers,
       ROUND(100.0 * COUNT(DISTINCT customer_unique_id) FILTER (WHERE purchase_month > first_month)
             / COUNT(DISTINCT customer_unique_id), 1) AS returning_pct
FROM c
WHERE purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY purchase_month ORDER BY purchase_month;

\echo
\echo Q10. What share of customers ever order again?
WITH c AS (
    SELECT customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue FROM os GROUP BY 1
)
SELECT CASE WHEN orders >= 3 THEN '3+' ELSE orders::TEXT END AS orders_placed,
       COUNT(*)                                              AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)    AS customer_pct,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS revenue_pct
FROM c GROUP BY 1 ORDER BY 1;

\echo
\echo Q11. Cohort retention: % of each first-order month ordering again N months later
-- Blank = that month is after Aug 2018, so it was not observed. 0.00 = nobody returned.
WITH c AS (
    SELECT customer_unique_id, purchase_month,
           MIN(purchase_month) OVER (PARTITION BY customer_unique_id) AS cohort
    FROM os
),
a AS (
    SELECT cohort,
           (EXTRACT(YEAR FROM AGE(purchase_month, cohort)) * 12
          + EXTRACT(MONTH FROM AGE(purchase_month, cohort)))::INT AS n,
           COUNT(DISTINCT customer_unique_id) AS customers
    FROM c
    WHERE cohort BETWEEN '2017-01-01' AND '2018-08-01' AND purchase_month <= '2018-08-01'
    GROUP BY 1, 2
),
grid AS (
    SELECT z.cohort, z.customers AS cohort_size, k AS n,
           100.0 * COALESCE(a.customers, 0) / z.customers AS pct
    FROM a z
    CROSS JOIN GENERATE_SERIES(1, 12) AS k
    LEFT JOIN a ON a.cohort = z.cohort AND a.n = k
    WHERE z.n = 0 AND z.cohort + MAKE_INTERVAL(months => k) <= '2018-08-01'
)
SELECT TO_CHAR(z.cohort, 'YYYY-MM') AS cohort, z.customers AS size,
       ROUND(MAX(pct) FILTER (WHERE g.n = 1), 2)  AS m1,
       ROUND(MAX(pct) FILTER (WHERE g.n = 2), 2)  AS m2,
       ROUND(MAX(pct) FILTER (WHERE g.n = 3), 2)  AS m3,
       ROUND(MAX(pct) FILTER (WHERE g.n = 4), 2)  AS m4,
       ROUND(MAX(pct) FILTER (WHERE g.n = 5), 2)  AS m5,
       ROUND(MAX(pct) FILTER (WHERE g.n = 6), 2)  AS m6,
       ROUND(MAX(pct) FILTER (WHERE g.n = 7), 2)  AS m7,
       ROUND(MAX(pct) FILTER (WHERE g.n = 8), 2)  AS m8,
       ROUND(MAX(pct) FILTER (WHERE g.n = 9), 2)  AS m9,
       ROUND(MAX(pct) FILTER (WHERE g.n = 10), 2) AS m10,
       ROUND(MAX(pct) FILTER (WHERE g.n = 11), 2) AS m11,
       ROUND(MAX(pct) FILTER (WHERE g.n = 12), 2) AS m12
FROM a z LEFT JOIN grid g ON g.cohort = z.cohort
WHERE z.n = 0
GROUP BY z.cohort, z.customers ORDER BY z.cohort;

\echo
\echo Q12. RFM: how large and how valuable is each customer segment?
-- Recency and monetary use NTILE(5), 5 = best. Frequency does not: 97% of
-- customers have exactly one order, so NTILE would hand identical customers
-- different scores at random. The order count is used directly instead.
WITH c AS (
    SELECT customer_unique_id, MAX(purchase_ts) AS last_order,
           COUNT(*) AS frequency, SUM(revenue) AS monetary
    FROM os WHERE revenue IS NOT NULL GROUP BY 1
),
s AS (
    SELECT *,
           NTILE(5) OVER (ORDER BY last_order, customer_unique_id) AS r,
           NTILE(5) OVER (ORDER BY monetary, customer_unique_id)   AS m
    FROM c
),
seg AS (
    SELECT *, CASE
        WHEN frequency >= 2 AND r >= 4 THEN '1 Active repeat'
        WHEN frequency >= 2            THEN '2 Lapsed repeat'
        WHEN r >= 4 AND m >= 4         THEN '3 Recent high spender'
        WHEN r >= 4                    THEN '4 Recent low spender'
        WHEN m >= 4                    THEN '5 Lapsed high spender'
        ELSE                                '6 Lapsed low spender' END AS segment
    FROM s
)
SELECT segment, COUNT(*) AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)         AS customer_pct,
       SUM(monetary)                                              AS revenue,
       ROUND(100 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS revenue_pct,
       ROUND(AVG(monetary), 2)                                    AS avg_spend
FROM seg GROUP BY 1 ORDER BY 1;

\echo
\echo ===== PAYMENTS =====
\echo
\echo Q13. How do customers pay?
SELECT payment_type, COUNT(*) AS payments,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                   AS payments_pct,
       SUM(payment_value)                                                   AS value,
       ROUND(100 * SUM(payment_value) / SUM(SUM(payment_value)) OVER (), 1) AS value_pct,
       ROUND(AVG(payment_installments), 1)                                  AS avg_installments
FROM order_payments GROUP BY 1 ORDER BY payments DESC;

\echo
\echo Q14. Do customers use more installments on larger credit-card payments?
SELECT CASE WHEN payment_value < 50   THEN '1: under 50'
            WHEN payment_value < 100  THEN '2: 50 to 100'
            WHEN payment_value < 200  THEN '3: 100 to 200'
            WHEN payment_value < 500  THEN '4: 200 to 500'
            WHEN payment_value < 1000 THEN '5: 500 to 1000'
            ELSE                           '6: 1000 and over' END AS value_band,
       COUNT(*)                                                      AS payments,
       ROUND(AVG(payment_installments), 1)                           AS avg_installments,
       ROUND(100.0 * AVG((payment_installments > 1)::INT), 1)        AS pct_using_installments
FROM order_payments WHERE payment_type = 'credit_card'
GROUP BY 1 ORDER BY 1;

\echo
\echo Q15. How many orders combine 2 or more payment methods?
WITH p AS (
    SELECT order_id, STRING_AGG(DISTINCT payment_type, ' + ') AS methods,
           COUNT(DISTINCT payment_type) AS method_count
    FROM order_payments GROUP BY 1
)
SELECT methods, COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM p), 2) AS pct_of_paid_orders
FROM p WHERE method_count >= 2 GROUP BY 1 ORDER BY 2 DESC;

\echo
\echo ===== DELIVERY AND SATISFACTION =====
\echo
\echo Q16. How long does delivery take, and how often is it late, overall?
SELECT COUNT(*) AS delivered_orders, ROUND(AVG(delivery_days), 1) AS avg_days,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days))::NUMERIC, 1) AS median_days,
       COUNT(*) FILTER (WHERE is_late) AS late_orders,
       ROUND(100.0 * AVG(is_late::INT), 1) AS late_pct
FROM os WHERE delivery_days IS NOT NULL;

\echo
\echo Q17. How do delivery time and lateness vary by customer state?
SELECT customer_state, COUNT(*) AS delivered_orders, ROUND(AVG(delivery_days), 1) AS avg_days,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days))::NUMERIC, 1) AS median_days,
       ROUND(100.0 * AVG(is_late::INT), 1) AS late_pct
FROM os WHERE delivery_days IS NOT NULL
GROUP BY 1 ORDER BY avg_days DESC;

\echo
\echo Q18. In which months were deliveries late most often?
SELECT TO_CHAR(purchase_month, 'YYYY-MM') AS month, COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_days), 1) AS avg_days, ROUND(100.0 * AVG(is_late::INT), 1) AS late_pct
FROM os
WHERE delivery_days IS NOT NULL AND purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY purchase_month ORDER BY purchase_month;

\echo
\echo Q19. How much does late delivery hurt the review score?
SELECT CASE WHEN is_late THEN 'late' ELSE 'on time' END AS delivery,
       COUNT(*) AS reviewed_orders, ROUND(AVG(review_score), 2) AS avg_review,
       ROUND(100.0 * AVG((review_score <= 2)::INT), 1) AS pct_1_2_star,
       ROUND(100.0 * AVG((review_score = 5)::INT), 1)  AS pct_5_star
FROM os WHERE is_late IS NOT NULL AND review_score IS NOT NULL
GROUP BY is_late ORDER BY is_late DESC;

\echo
\echo Q20. What does the review-score distribution look like?
SELECT review_score, COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct
FROM os WHERE review_score IS NOT NULL GROUP BY 1 ORDER BY 1 DESC;

\echo
\echo Q21. Where do 1-star reviews come from?
SELECT CASE WHEN is_late THEN 'delivered late'
            WHEN NOT is_late THEN 'delivered on time'
            ELSE 'not delivered' END AS outcome,
       COUNT(*) AS reviewed_orders,
       COUNT(*) FILTER (WHERE review_score = 1) AS one_star,
       ROUND(100.0 * COUNT(*) FILTER (WHERE review_score = 1)
             / SUM(COUNT(*) FILTER (WHERE review_score = 1)) OVER (), 1) AS pct_of_all_one_star,
       ROUND(100.0 * AVG((review_score = 1)::INT), 1) AS one_star_rate
FROM os WHERE review_score IS NOT NULL
GROUP BY 1 ORDER BY one_star DESC;

\echo
\echo ===== SELLERS =====
\echo
\echo Q22. Who are the top 10 sellers?
SELECT DENSE_RANK() OVER (ORDER BY SUM(i.price) DESC) AS rank,
       i.seller_id, s.seller_state, COUNT(DISTINCT i.order_id) AS orders, SUM(i.price) AS revenue
FROM order_items i JOIN sellers s USING (seller_id)
GROUP BY i.seller_id, s.seller_state ORDER BY rank LIMIT 10;

\echo
\echo Q23. How concentrated is revenue among sellers?
WITH s AS (SELECT seller_id, SUM(price) AS revenue FROM order_items GROUP BY 1),
d AS (SELECT revenue, NTILE(10) OVER (ORDER BY revenue DESC, seller_id) AS decile FROM s)
SELECT decile, COUNT(*) AS sellers, SUM(revenue) AS revenue,
       ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_pct,
       ROUND(100 * SUM(SUM(revenue)) OVER (ORDER BY decile) / SUM(SUM(revenue)) OVER (), 1) AS cumulative_pct
FROM d GROUP BY 1 ORDER BY 1;

\echo
\echo Q24. Risk list: sellers with more than 50 orders and an average review below 3
WITH so AS (SELECT seller_id, order_id, SUM(price) AS revenue FROM order_items GROUP BY 1, 2)
SELECT so.seller_id, s.seller_state, COUNT(*) AS orders, SUM(so.revenue) AS revenue,
       ROUND(AVG(os.review_score), 2) AS avg_review,
       ROUND(100.0 * AVG(os.is_late::INT), 1) AS late_pct
FROM so JOIN os USING (order_id) JOIN sellers s USING (seller_id)
GROUP BY 1, 2
HAVING COUNT(*) > 50 AND AVG(os.review_score) < 3
ORDER BY avg_review;

\echo
\echo Q25. What share of orders is canceled or never fulfilled?
SELECT order_status, COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM os GROUP BY 1 ORDER BY 2 DESC;

\echo
\echo Example: scorecard for the top seller
SELECT * FROM seller_scorecard((
    SELECT seller_id FROM order_items GROUP BY 1 ORDER BY SUM(price) DESC LIMIT 1));
