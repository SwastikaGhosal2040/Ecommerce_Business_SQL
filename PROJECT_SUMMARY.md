# Project Summary: E-commerce Business Analysis with SQL

**Author:** Swastika Ghosal
**Tool:** SQL (MySQL 8.0)
**Data:** Olist Brazilian E-commerce dataset: 99,441 orders placed between September 2016 and October 2018

## Objective

Olist is an online marketplace that connects sellers with customers across Brazil. This project uses SQL to find out how the business is growing, who its customers are, how well it delivers, and where it can improve.

## Main finding

Olist grew quickly, but almost entirely by winning new customers. Revenue in January–August 2018 was 2.37 times the same period in 2017, yet only 3.1% of customers ever ordered again.

## What was done

1. **Designed the database:** 9 related tables with primary and foreign keys.
2. **Loaded and cleaned the data:** imported the CSV files, added 2 missing category translations, corrected misspelled column names and added indexes.
3. **Created reusable objects:** the views `order_summary` (one row per order) and `seller_scorecard` (one row per seller), and the function `seller_scorecard(seller_id)` for a single seller.
4. **Tested the data:** all 21 integrity tests passed, and 3 statistical tests were run.
5. **Answered 25 business questions** on sales, customers, payments, delivery and sellers.

**SQL skills used:** joins, aggregation, `CASE`, subqueries, CTEs, window functions, views, a stored function, indexes, cohort analysis and RFM customer segmentation.

## Key results

| Area | Result |
|---|---|
| Revenue | R$13.59 million, plus R$2.25 million freight |
| Unique customers | 96,096 |
| Average order value | R$137.75 (median R$86.90) |
| Top category | Health and beauty, R$1.26 million |
| Top state | São Paulo, 38% of revenue |
| Most used payment type | Credit card, 78% of payment value |
| Average delivery time | 12.6 days |
| Late deliveries | 6.8% |
| Average review score | 4.09 out of 5 |

## Insights

- **Growth levelled off in 2018.** Monthly orders stayed between about 6,200 and 7,300 from January to August.
- **Lapsed high spenders matter most.** 21,159 one-time customers who have not ordered recently account for 42% of revenue.
- **Late delivery goes with poor reviews.** Late orders average 2.27 stars, against 4.29 for on-time orders.
- **Lateness is not the only problem.** 52% of 1-star reviews are for orders that arrived on time.
- **Revenue depends on a few sellers.** The top 10% of sellers earn 67.6% of it.

## Recommendations

1. Run win-back offers, starting with the lapsed high spenders.
2. Reduce late deliveries, starting with Rio de Janeiro, where 12% are late.
3. Give more realistic delivery estimates in Alagoas and Maranhão, which have the highest late rates.
4. Read the comments on 1-star reviews of on-time orders to find product and service problems.
5. Plan extra delivery capacity for November, when Black Friday demand pushed lateness to 12.4%.

## Limitations

- Only January 2017 to August 2018 has complete data, so monthly comparisons use that period.
- The results show patterns, not proven causes. Late delivery is strongly linked to poor reviews, but other factors may contribute.

Full results, definitions and steps to run the project are in [README.md](README.md).
