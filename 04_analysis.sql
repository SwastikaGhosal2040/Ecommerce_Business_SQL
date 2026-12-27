-- =====================================================================
-- 04_analysis.sql : 25 business questions (MySQL 8.0)
--
-- Run after 05_views_functions.sql.
--
-- Definitions
--   Revenue  = total item price without freight, for every order that has
--              items, whatever its status. Amounts are in Brazilian reais (R$).
--   Customer = customer_unique_id (a person), never customer_id (one order).
--   Late     = delivered on a later date than estimated.
--   The data is only complete from Jan 2017 to Aug 2018.
-- =====================================================================

USE olist;

-- ===== SALES =========================================================

-- Q1. What are the headline numbers?
SELECT COUNT(*)                           AS orders,
       COUNT(DISTINCT customer_unique_id) AS customers,
       SUM(revenue)                       AS revenue,
       SUM(freight)                       AS freight,
       ROUND(AVG(revenue), 2)             AS avg_order_value,
       ROUND(AVG(review_score), 2)        AS avg_review
FROM order_summary;

-- Q1b. What is the median order value?
-- The median is the middle row, or the average of the two middle rows.
WITH ranked AS (
    SELECT revenue,
           ROW_NUMBER() OVER (ORDER BY revenue) AS row_num,
           COUNT(*) OVER ()                     AS total_rows
    FROM order_summary
    WHERE revenue IS NOT NULL
)
SELECT ROUND(AVG(revenue), 2) AS median_order_value
FROM ranked
WHERE row_num IN (FLOOR((total_rows + 1) / 2), CEIL((total_rows + 1) / 2));

-- Q2. How do revenue, orders and average order value move month by month?
WITH monthly AS (
    SELECT purchase_month, COUNT(*) AS orders, SUM(revenue) AS revenue, AVG(revenue) AS aov
    FROM order_summary
    WHERE purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
    GROUP BY purchase_month
)
SELECT purchase_month, orders, revenue, ROUND(aov, 2) AS avg_order_value,
       ROUND(100 * (revenue / LAG(revenue) OVER (ORDER BY purchase_month) - 1), 1) AS revenue_growth_pct,
       ROUND(100 * (orders / LAG(orders) OVER (ORDER BY purchase_month) - 1), 1)   AS orders_growth_pct
FROM monthly
ORDER BY purchase_month;

-- Q3. How does Jan-Aug 2018 compare with Jan-Aug 2017?
WITH yearly AS (
    SELECT YEAR(purchase_ts) AS order_year, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM order_summary
    WHERE MONTH(purchase_ts) <= 8 AND YEAR(purchase_ts) IN (2017, 2018)
    GROUP BY YEAR(purchase_ts)
)
SELECT order_year, orders, revenue,
       ROUND(orders / LAG(orders) OVER (ORDER BY order_year), 2)   AS orders_multiple,
       ROUND(revenue / LAG(revenue) OVER (ORDER BY order_year), 2) AS revenue_multiple
FROM yearly
ORDER BY order_year;

-- Q4. Which 10 categories earn the most revenue?
SELECT COALESCE(t.product_category_name_english, 'unknown') AS category,
       SUM(i.price)                                         AS revenue,
       COUNT(*)                                             AS units,
       ROUND(AVG(i.price), 2)                               AS avg_price,
       ROUND(100 * SUM(i.price) / (SELECT SUM(price) FROM order_items), 1) AS revenue_pct
FROM order_items i
JOIN products p ON p.product_id = i.product_id
LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
GROUP BY category
ORDER BY revenue DESC
LIMIT 10;

-- Q5. Which 10 categories sell the most units?
SELECT COALESCE(t.product_category_name_english, 'unknown') AS category,
       COUNT(*)                                             AS units,
       SUM(i.price)                                         AS revenue
FROM order_items i
JOIN products p ON p.product_id = i.product_id
LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
GROUP BY category
ORDER BY units DESC
LIMIT 10;

-- Q6. Which customer states bring in the revenue?
WITH states AS (
    SELECT customer_state, COUNT(*) AS orders, SUM(revenue) AS revenue, AVG(revenue) AS aov
    FROM order_summary
    GROUP BY customer_state
)
SELECT customer_state, orders, revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (), 1) AS revenue_pct,
       ROUND(100 * SUM(revenue) OVER (ORDER BY revenue DESC) / SUM(revenue) OVER (), 1) AS cumulative_pct,
       ROUND(aov, 2) AS avg_order_value
FROM states
ORDER BY revenue DESC;

-- Q7. Where do goods flow? Revenue in R$ thousand,
--     from seller state (rows) to customer state (columns)
SELECT s.seller_state AS from_state,
       ROUND(SUM(CASE WHEN c.customer_state = 'SP' THEN i.price ELSE 0 END) / 1000, 1) AS to_sp,
       ROUND(SUM(CASE WHEN c.customer_state = 'RJ' THEN i.price ELSE 0 END) / 1000, 1) AS to_rj,
       ROUND(SUM(CASE WHEN c.customer_state = 'MG' THEN i.price ELSE 0 END) / 1000, 1) AS to_mg,
       ROUND(SUM(CASE WHEN c.customer_state = 'RS' THEN i.price ELSE 0 END) / 1000, 1) AS to_rs,
       ROUND(SUM(CASE WHEN c.customer_state = 'PR' THEN i.price ELSE 0 END) / 1000, 1) AS to_pr,
       ROUND(SUM(CASE WHEN c.customer_state NOT IN ('SP', 'RJ', 'MG', 'RS', 'PR')
                      THEN i.price ELSE 0 END) / 1000, 1)                              AS to_other,
       ROUND(SUM(i.price) / 1000, 1)                                                   AS total,
       ROUND(100 * SUM(i.price) / (SELECT SUM(price) FROM order_items), 1)             AS pct_of_all
FROM order_items i
JOIN sellers s   ON s.seller_id = i.seller_id
JOIN orders o    ON o.order_id = i.order_id
JOIN customers c ON c.customer_id = o.customer_id
GROUP BY s.seller_state
ORDER BY SUM(i.price) DESC
LIMIT 8;

-- Q8. How big was Black Friday week (20-26 Nov 2017) against a normal week?
--     Normal week = average of the 8 weeks before it (25 Sep to 19 Nov).
WITH periods AS (
    SELECT SUM(CASE WHEN purchase_ts >= '2017-11-20' THEN 1 ELSE 0 END)           AS bf_orders,
           SUM(CASE WHEN purchase_ts <  '2017-11-20' THEN 1 ELSE 0 END) / 8       AS normal_orders,
           SUM(CASE WHEN purchase_ts >= '2017-11-20' THEN revenue ELSE 0 END)     AS bf_revenue,
           SUM(CASE WHEN purchase_ts <  '2017-11-20' THEN revenue ELSE 0 END) / 8 AS normal_revenue
    FROM order_summary
    WHERE purchase_ts >= '2017-09-25' AND purchase_ts < '2017-11-27'
)
SELECT bf_orders, ROUND(normal_orders) AS normal_orders,
       ROUND(bf_orders / normal_orders, 2)   AS orders_multiple,
       bf_revenue, ROUND(normal_revenue, 2)  AS normal_revenue,
       ROUND(bf_revenue / normal_revenue, 2) AS revenue_multiple
FROM periods;

-- ===== CUSTOMERS =====================================================

-- Q9. How many customers each month are new, and how many are returning?
WITH customer_orders AS (
    SELECT customer_unique_id, purchase_month,
           MIN(purchase_month) OVER (PARTITION BY customer_unique_id) AS first_month
    FROM order_summary
)
SELECT purchase_month,
       COUNT(DISTINCT CASE WHEN purchase_month = first_month THEN customer_unique_id END) AS new_customers,
       COUNT(DISTINCT CASE WHEN purchase_month > first_month THEN customer_unique_id END) AS returning_customers,
       ROUND(100 * COUNT(DISTINCT CASE WHEN purchase_month > first_month THEN customer_unique_id END)
                 / COUNT(DISTINCT customer_unique_id), 1)                                 AS returning_pct
FROM customer_orders
WHERE purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY purchase_month
ORDER BY purchase_month;

-- Q10. What share of customers ever order again?
WITH customer_totals AS (
    SELECT customer_unique_id, COUNT(*) AS orders, SUM(revenue) AS revenue
    FROM order_summary
    GROUP BY customer_unique_id
),
order_groups AS (
    SELECT CASE WHEN orders = 1 THEN '1' WHEN orders = 2 THEN '2' ELSE '3+' END AS orders_placed,
           COUNT(*) AS customers, SUM(revenue) AS revenue
    FROM customer_totals
    GROUP BY orders_placed
)
SELECT orders_placed, customers,
       ROUND(100 * customers / SUM(customers) OVER (), 2) AS customer_pct,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2)     AS revenue_pct
FROM order_groups
ORDER BY orders_placed;

-- Q11. Cohort retention: % of each first-order month ordering again N months later
--      0.00 = nobody returned. NULL = that month is after Aug 2018 (no data yet).
WITH customer_orders AS (
    SELECT customer_unique_id, purchase_month,
           MIN(purchase_month) OVER (PARTITION BY customer_unique_id) AS cohort
    FROM order_summary
),
activity AS (
    SELECT cohort, TIMESTAMPDIFF(MONTH, cohort, purchase_month) AS months_later,
           COUNT(DISTINCT customer_unique_id) AS customers
    FROM customer_orders
    WHERE cohort BETWEEN '2017-01-01' AND '2018-08-01' AND purchase_month <= '2018-08-01'
    GROUP BY cohort, months_later
),
cohorts AS (
    SELECT cohort, customers AS size, TIMESTAMPDIFF(MONTH, cohort, '2018-08-01') AS months_seen
    FROM activity
    WHERE months_later = 0
)
SELECT c.cohort, c.size,
       CASE WHEN c.months_seen >= 1 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 1 THEN a.customers ELSE 0 END) / c.size, 2) END AS m1,
       CASE WHEN c.months_seen >= 2 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 2 THEN a.customers ELSE 0 END) / c.size, 2) END AS m2,
       CASE WHEN c.months_seen >= 3 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 3 THEN a.customers ELSE 0 END) / c.size, 2) END AS m3,
       CASE WHEN c.months_seen >= 4 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 4 THEN a.customers ELSE 0 END) / c.size, 2) END AS m4,
       CASE WHEN c.months_seen >= 5 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 5 THEN a.customers ELSE 0 END) / c.size, 2) END AS m5,
       CASE WHEN c.months_seen >= 6 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 6 THEN a.customers ELSE 0 END) / c.size, 2) END AS m6,
       CASE WHEN c.months_seen >= 7 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 7 THEN a.customers ELSE 0 END) / c.size, 2) END AS m7,
       CASE WHEN c.months_seen >= 8 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 8 THEN a.customers ELSE 0 END) / c.size, 2) END AS m8,
       CASE WHEN c.months_seen >= 9 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 9 THEN a.customers ELSE 0 END) / c.size, 2) END AS m9,
       CASE WHEN c.months_seen >= 10 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 10 THEN a.customers ELSE 0 END) / c.size, 2) END AS m10,
       CASE WHEN c.months_seen >= 11 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 11 THEN a.customers ELSE 0 END) / c.size, 2) END AS m11,
       CASE WHEN c.months_seen >= 12 THEN ROUND(100 * SUM(CASE WHEN a.months_later = 12 THEN a.customers ELSE 0 END) / c.size, 2) END AS m12
FROM cohorts c
JOIN activity a ON a.cohort = c.cohort
GROUP BY c.cohort, c.size, c.months_seen
ORDER BY c.cohort;

-- Q12. RFM: how large and how valuable is each customer segment?
--      Recency and spend use NTILE(5), where 5 is best. Frequency uses the
--      real order count: 97% of customers have one order, so NTILE would give
--      identical customers different scores.
WITH customer_totals AS (
    SELECT customer_unique_id, MAX(purchase_ts) AS last_order,
           COUNT(*) AS frequency, SUM(revenue) AS spend
    FROM order_summary
    WHERE revenue IS NOT NULL
    GROUP BY customer_unique_id
),
scores AS (
    SELECT customer_unique_id, frequency, spend,
           NTILE(5) OVER (ORDER BY last_order, customer_unique_id) AS r,
           NTILE(5) OVER (ORDER BY spend, customer_unique_id)      AS m
    FROM customer_totals
),
segments AS (
    SELECT spend,
           CASE WHEN frequency >= 2 AND r >= 4 THEN '1 Active repeat'
                WHEN frequency >= 2            THEN '2 Lapsed repeat'
                WHEN r >= 4 AND m >= 4         THEN '3 Recent high spender'
                WHEN r >= 4                    THEN '4 Recent low spender'
                WHEN m >= 4                    THEN '5 Lapsed high spender'
                ELSE                                '6 Lapsed low spender' END AS segment
    FROM scores
),
totals AS (
    SELECT segment, COUNT(*) AS customers, SUM(spend) AS revenue
    FROM segments
    GROUP BY segment
)
SELECT segment, customers,
       ROUND(100 * customers / SUM(customers) OVER (), 1) AS customer_pct,
       revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (), 1)     AS revenue_pct,
       ROUND(revenue / customers, 2)                      AS avg_spend
FROM totals
ORDER BY segment;

-- ===== PAYMENTS ======================================================

-- Q13. How do customers pay?
WITH types AS (
    SELECT payment_type, COUNT(*) AS payments, SUM(payment_value) AS total_value,
           AVG(payment_installments) AS installments
    FROM order_payments
    GROUP BY payment_type
)
SELECT payment_type, payments,
       ROUND(100 * payments / SUM(payments) OVER (), 1)       AS payments_pct,
       total_value,
       ROUND(100 * total_value / SUM(total_value) OVER (), 1) AS value_pct,
       ROUND(installments, 1)                                 AS avg_installments
FROM types
ORDER BY payments DESC;

-- Q14. Do customers use more installments on larger credit-card payments?
SELECT CASE WHEN payment_value < 50   THEN '1: under 50'
            WHEN payment_value < 100  THEN '2: 50 to 100'
            WHEN payment_value < 200  THEN '3: 100 to 200'
            WHEN payment_value < 500  THEN '4: 200 to 500'
            WHEN payment_value < 1000 THEN '5: 500 to 1000'
            ELSE                           '6: 1000 and over' END AS value_band,
       COUNT(*)                            AS payments,
       ROUND(AVG(payment_installments), 1) AS avg_installments,
       ROUND(100 * AVG(CASE WHEN payment_installments > 1 THEN 1 ELSE 0 END), 1) AS pct_using_installments
FROM order_payments
WHERE payment_type = 'credit_card'
GROUP BY value_band
ORDER BY value_band;

-- Q15. How many orders combine 2 or more payment methods?
SELECT COUNT(*) AS paid_orders,
       SUM(CASE WHEN payment_methods >= 2 THEN 1 ELSE 0 END) AS orders_with_2_or_more,
       ROUND(100 * AVG(CASE WHEN payment_methods >= 2 THEN 1 ELSE 0 END), 2) AS pct
FROM order_summary
WHERE payment_methods IS NOT NULL;

-- ===== DELIVERY AND SATISFACTION =====================================

-- Q16. How long does delivery take, and how often is it late, overall?
WITH ranked AS (
    SELECT delivery_days, is_late,
           ROW_NUMBER() OVER (ORDER BY delivery_days) AS row_num,
           COUNT(*) OVER ()                           AS total_rows
    FROM order_summary
    WHERE delivery_days IS NOT NULL
)
SELECT COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_days), 1) AS avg_days,
       ROUND(AVG(CASE WHEN row_num IN (FLOOR((total_rows + 1) / 2), CEIL((total_rows + 1) / 2))
                      THEN delivery_days END), 1) AS median_days,
       SUM(is_late)                  AS late_orders,
       ROUND(100 * AVG(is_late), 1)  AS late_pct
FROM ranked;

-- Q17. How do delivery time and lateness vary by customer state?
WITH ranked AS (
    SELECT customer_state, delivery_days, is_late,
           ROW_NUMBER() OVER (PARTITION BY customer_state ORDER BY delivery_days) AS row_num,
           COUNT(*) OVER (PARTITION BY customer_state)                            AS total_rows
    FROM order_summary
    WHERE delivery_days IS NOT NULL
)
SELECT customer_state, COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_days), 1) AS avg_days,
       ROUND(AVG(CASE WHEN row_num IN (FLOOR((total_rows + 1) / 2), CEIL((total_rows + 1) / 2))
                      THEN delivery_days END), 1) AS median_days,
       ROUND(100 * AVG(is_late), 1) AS late_pct
FROM ranked
GROUP BY customer_state
ORDER BY AVG(delivery_days) DESC;

-- Q18. In which months were deliveries late most often?
SELECT purchase_month, COUNT(*) AS delivered_orders,
       ROUND(AVG(delivery_days), 1) AS avg_days,
       ROUND(100 * AVG(is_late), 1) AS late_pct
FROM order_summary
WHERE delivery_days IS NOT NULL AND purchase_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY purchase_month
ORDER BY purchase_month;

-- Q19. How much does late delivery hurt the review score?
SELECT CASE WHEN is_late = 1 THEN 'late' ELSE 'on time' END AS delivery,
       COUNT(*)                    AS reviewed_orders,
       ROUND(AVG(review_score), 2) AS avg_review,
       ROUND(100 * AVG(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END), 1) AS pct_1_2_star,
       ROUND(100 * AVG(CASE WHEN review_score = 5 THEN 1 ELSE 0 END), 1)  AS pct_5_star
FROM order_summary
WHERE is_late IS NOT NULL AND review_score IS NOT NULL
GROUP BY delivery
ORDER BY delivery;

-- Q20. What does the review-score distribution look like?
WITH review_counts AS (
    SELECT review_score, COUNT(*) AS orders
    FROM order_summary
    WHERE review_score IS NOT NULL
    GROUP BY review_score
)
SELECT review_score, orders, ROUND(100 * orders / SUM(orders) OVER (), 1) AS pct
FROM review_counts
ORDER BY review_score DESC;

-- Q21. Where do 1-star reviews come from?
WITH outcomes AS (
    SELECT CASE WHEN is_late = 1 THEN 'delivered late'
                WHEN is_late = 0 THEN 'delivered on time'
                ELSE 'not delivered' END AS outcome,
           COUNT(*) AS reviewed_orders,
           SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END) AS one_star
    FROM order_summary
    WHERE review_score IS NOT NULL
    GROUP BY outcome
)
SELECT outcome, reviewed_orders, one_star,
       ROUND(100 * one_star / SUM(one_star) OVER (), 1) AS pct_of_all_one_star,
       ROUND(100 * one_star / reviewed_orders, 1)       AS one_star_rate
FROM outcomes
ORDER BY one_star DESC;

-- ===== SELLERS =======================================================

-- Q22. Who are the top 10 sellers?
WITH seller_totals AS (
    SELECT i.seller_id, s.seller_state, COUNT(DISTINCT i.order_id) AS orders, SUM(i.price) AS revenue
    FROM order_items i
    JOIN sellers s ON s.seller_id = i.seller_id
    GROUP BY i.seller_id, s.seller_state
)
SELECT DENSE_RANK() OVER (ORDER BY revenue DESC) AS seller_rank,
       seller_id, seller_state, orders, revenue
FROM seller_totals
ORDER BY seller_rank
LIMIT 10;

-- Q23. How concentrated is revenue among sellers? (group 1 = top 10%)
WITH seller_totals AS (
    SELECT seller_id, SUM(price) AS revenue FROM order_items GROUP BY seller_id
),
ranked AS (
    SELECT revenue, NTILE(10) OVER (ORDER BY revenue DESC, seller_id) AS seller_group
    FROM seller_totals
),
group_totals AS (
    SELECT seller_group, COUNT(*) AS sellers, SUM(revenue) AS revenue
    FROM ranked
    GROUP BY seller_group
)
SELECT seller_group, sellers, revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (), 1) AS revenue_pct,
       ROUND(100 * SUM(revenue) OVER (ORDER BY seller_group) / SUM(revenue) OVER (), 1) AS cumulative_pct
FROM group_totals
ORDER BY seller_group;

-- Q24. Risk list: sellers with more than 50 orders and an average review below 3
SELECT seller_id, seller_state, orders, revenue, avg_review, late_pct
FROM seller_scorecard
WHERE orders > 50 AND avg_review < 3
ORDER BY avg_review;

-- Q25. What share of orders is canceled or never fulfilled?
WITH status_counts AS (
    SELECT order_status, COUNT(*) AS orders FROM orders GROUP BY order_status
)
SELECT order_status, orders, ROUND(100 * orders / SUM(orders) OVER (), 2) AS pct
FROM status_counts
ORDER BY orders DESC;

-- Example: the scorecard of one seller, using the function
SELECT seller_scorecard('4869f7a5dfa277a7dca6462dcf3b52b2') AS scorecard;
