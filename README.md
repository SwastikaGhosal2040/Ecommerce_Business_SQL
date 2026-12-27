# E-commerce Business Analysis with SQL

A SQL analysis (MySQL 8.0) of about 100,000 real, anonymised orders from Olist, a Brazilian marketplace, placed between September 2016 and October 2018. It designs and loads a relational schema, tests it, and answers 25 business questions on sales, customers, payments, delivery and sellers.

**Main finding:** Olist grew quickly, with revenue up 2.4× year on year, but almost entirely by winning new customers. Only 3.1% ever ordered again.

## Files

| File | What it does |
|---|---|
| [01_schema.sql](01_schema.sql) | Creates the 9 source tables with primary and foreign keys |
| [02_load_clean.sql](02_load_clean.sql) | Loads the CSV files, cleans them, adds indexes, builds `geo_zip` |
| [05_views_functions.sql](05_views_functions.sql) | Two reusable views, `order_summary` and `seller_scorecard`, and the function `seller_scorecard(seller_id)` |
| [03_tests.sql](03_tests.sql) | 21 integrity tests and 3 statistical tests |
| [04_analysis.sql](04_analysis.sql) | 25 business questions (CTEs, window functions, cohorts, RFM) |
| [PROJECT_BRIEF.md](PROJECT_BRIEF.md) | The original project brief |
| [DATA_PROFILE.md](DATA_PROFILE.md) | Column-by-column profile of the source files |

## How to run

You need MySQL 8.0. The whole project is written in SQL, with no other language.

1. Unzip `data/olist_geolocation_dataset.csv.gz` in the `data` folder (7-Zip works on Windows), so that `data/olist_geolocation_dataset.csv` exists.
2. Open a terminal in the project folder and start MySQL:

   ```
   mysql --local-infile=1 --default-character-set=utf8mb4 -u root -p
   ```

3. Run these lines. The first one lets MySQL read the CSV files. File 05 comes before 03 and 04 because both use its views.

   ```sql
   SET GLOBAL local_infile = 1;
   source 01_schema.sql
   source 02_load_clean.sql
   source 05_views_functions.sql
   source 03_tests.sql
   source 04_analysis.sql
   ```

`01_schema.sql` deletes and recreates the `olist` database, so don't keep other work in it. Once the data is loaded, you can also open 03 and 04 in MySQL Workbench and run the questions one at a time.

## Definitions

- **Revenue** is the sum of item prices, without freight, for every order that has items, whatever its status.
- **Customer** means `customer_unique_id`. The `customer_id` column changes with every order, so counting it would hide repeat customers.
- **Late** means delivered on a later calendar date than estimated.
- **Review score** is the latest review for each order.

## Results

### Sales

| Measure | Value |
|---|---|
| Orders | 99,441 |
| Unique customers | 96,096 |
| Revenue | R$13.59 M, plus R$2.25 M freight |
| Average order value | R$137.75 (median R$86.90) |
| Jan–Aug 2018 vs Jan–Aug 2017 | revenue 2.37×, orders 2.35× |

- **Growth levelled off.** Monthly orders rose from 800 in January 2017 to 7,269 in January 2018, then stayed between about 6,200 and 7,200.
- **Black Friday 2017** week had 3,008 orders, 2.8× the average of the previous eight weeks. November was the busiest month, with 7,544 orders.
- **Top categories:** health and beauty (R$1.26 M), watches and gifts (R$1.21 M), bed, bath and table (R$1.04 M).
- **Geography:** São Paulo customers bring 38% of revenue, and SP, RJ and MG together 63%. Sellers in SP supply 64%.

### Customers

- **3.1% of customers (2,997) ordered more than once.** They bring in 5.7% of revenue.
- **No monthly cohort retains well.** In every cohort, fewer than 0.8% of customers order again in any single later month.
- **The largest opportunity is lapsed high spenders:** 21,159 one-time customers who spent R$269 on average and make up 42% of revenue.

RFM segments use `NTILE(5)` for recency and spend. Frequency uses the actual order count, because 97% of customers have one order and `NTILE` would give identical customers different scores.

### Payments

| Type | Share of payments | Share of value |
|---|---|---|
| Credit card | 73.9% | 78.3% |
| Boleto (bank slip) | 19.0% | 17.9% |
| Voucher | 5.6% | 2.4% |
| Debit card | 1.5% | 1.4% |

- Average credit-card installments rise from 1.7 on payments under R$50 to 7.8 on payments of R$1,000 or more.
- 2,246 orders (2.3%) combine two or more payment methods.

### Delivery and satisfaction

- Delivery takes 12.6 days on average (median 10.2), and 6.8% of deliveries are late.
- São Paulo averages 8.8 days. Roraima, Amapá and Amazonas average 26 to 29.
- **Slow is not the same as late.** Amazonas and Amapá are slow but only about 3% late, because their estimates are realistic. Alagoas (21%) and Maranhão (17%) have the highest late rates.
- Lateness peaked at 19.0% in March 2018, 14.1% in February 2018 and 12.4% in November 2017.

| Delivery | Average review | 1–2 stars |
|---|---|---|
| On time | 4.29 | 9.3% |
| Late | 2.27 | 62.4% |

### Sellers

- The top 10% of sellers earn 67.6% of revenue.
- Two sellers have more than 50 orders and an average review below 3:

| Seller | Orders | Revenue | Average review | Late |
|---|---|---|---|---|
| `1ca7077d890b907f89be8c954a02686a` | 115 | R$13,342 | 2.33 | 16.7% |
| `2eb70248d66e0e3ef83659f71b244378` | 202 | R$42,629 | 2.70 | 11.2% |

## Tests

All 21 integrity tests pass. They cover row counts, missing links between tables, and whether `order_summary` matches the raw totals exactly.

- **775 orders have no items.** 767 of them are unavailable or canceled.
- **249 orders were paid more than R$1 above or below price plus freight.** 229 of them paid more and used installments, which fits installment interest. The largest gap is R$182.81.

| Null hypothesis | Result |
|---|---|
| Late and on-time orders have the same average review | Rejected: 2.27 vs 4.29, Welch t = −100.8, p < 0.001 |
| Freight share is unrelated to review score | Rejected, but negligible: Spearman ρ = −0.026, p < 0.001 |
| Delivery days are equal across states | Rejected: F = 783, p < 0.001; state explains 17% of the variation |

Each test statistic is compared with its critical value for p = 0.001, because SQL has no built-in p-value function.

## Where the results differ from the brief

| Brief | This analysis | Why |
|---|---|---|
| Late orders produce most 1-star reviews | They produce 30% | 52% come from on-time orders and 18% from orders not delivered. Late orders do have a far higher 1-star rate: 54% vs 7%. |
| 12.1 days average delivery, SP 8.3 | 12.6 days, SP 8.8 | This analysis keeps part-days. The brief's figures are consistent with counting whole days only. |
| 99,225 reviews | 99,224 | The file has 99,224 rows, as `DATA_PROFILE.md` also shows. |
| Top 10% of sellers earn 67.5% | 67.6% | 10% of 3,095 sellers is not a whole number. `NTILE(10)` puts 310 in the top group. |

The brief suggests some PostgreSQL features. This project uses plain SQL that runs in MySQL instead: `ROW_NUMBER()` replaces `DISTINCT ON` and `PERCENTILE_CONT`, and `LOAD DATA` replaces `\copy`. A MySQL function can return only one value, so `seller_scorecard(seller_id)` returns its four measures as one JSON object. A view with the same name lists all sellers.

## Recommendations

1. **Win customers back.** Start with the 21,159 lapsed high spenders, and test reminder offers 30 and 60 days after purchase.
2. **Reduce late deliveries.** Set dispatch deadlines for sellers and track carriers, starting with Rio de Janeiro: 12% of its 12,350 deliveries are late.
3. **Fix delivery estimates** in Alagoas and Maranhão, where late rates are highest.
4. **Look beyond lateness.** Over half of 1-star reviews follow on-time deliveries, so review the comments for product and service problems.
5. **Follow up undelivered orders early.** 71% of the reviews on them give 1 star.
6. **Review the two sellers on the risk list,** and run that query regularly.
7. **Prepare for November.** Lateness rose to 12.4% when Black Friday demand arrived.
8. **Test interest-free installments on expensive items.** Larger payments use more installments, but this data cannot show that installments cause larger orders.

## Limitations

- Data is complete only from January 2017 to August 2018, so monthly comparisons use that period.
- Recent customers have had less time to return, so the repeat rate slightly understates their long-term behaviour.
- These are observed patterns, not experiments. Late delivery is strongly linked to poor reviews, but other causes may contribute.

## Data source

Olist Brazilian E-commerce dataset, licensed CC BY-NC-SA 4.0.