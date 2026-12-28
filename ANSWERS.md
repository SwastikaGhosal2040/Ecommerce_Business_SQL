# Answers to the 25 Business Questions

These answers come from running [04_analysis.sql](04_analysis.sql). The question numbers match the numbers in that file, which contains the full result tables.

Revenue means item prices without freight, in Brazilian reais (R$). Monthly results cover January 2017 to August 2018, the period with complete data.

## Sales

### Q1. What are the headline numbers?

| Measure | Value |
|---|---|
| Orders | 99,441 |
| Unique customers | 96,096 |
| Revenue | R$13,591,643.70 |
| Freight | R$2,251,909.54 |
| Average order value | R$137.75 |
| Median order value | R$86.90 |
| Average review score | 4.09 out of 5 |

### Q2. How do revenue, orders and average order value move month by month?

Orders grew from 800 in January 2017 to 7,269 in January 2018, then stayed between 6,167 and 7,211 a month. The best month was November 2017, with 7,544 orders and R$1,010,271 in revenue, up 52.1% on October. Average order value stayed between R$125 and R$153.

### Q3. How does January–August 2018 compare with January–August 2017?

| Year | Orders | Revenue |
|---|---|---|
| 2017 | 22,968 | R$3,113,000 |
| 2018 | 53,991 | R$7,385,906 |

Orders were 2.35 times higher and revenue was 2.37 times higher.

### Q4. Which 10 categories earn the most revenue?

| Rank | Category | Revenue | Share |
|---|---|---|---|
| 1 | Health and beauty | R$1,258,681 | 9.3% |
| 2 | Watches and gifts | R$1,205,006 | 8.9% |
| 3 | Bed, bath and table | R$1,036,989 | 7.6% |
| 4 | Sports and leisure | R$988,049 | 7.3% |
| 5 | Computers and accessories | R$911,954 | 6.7% |
| 6 | Furniture and decor | R$729,762 | 5.4% |
| 7 | Cool stuff | R$635,291 | 4.7% |
| 8 | Housewares | R$632,249 | 4.7% |
| 9 | Auto | R$592,720 | 4.4% |
| 10 | Garden tools | R$485,256 | 3.6% |

### Q5. Which 10 categories sell the most units?

| Rank | Category | Units |
|---|---|---|
| 1 | Bed, bath and table | 11,115 |
| 2 | Health and beauty | 9,670 |
| 3 | Sports and leisure | 8,641 |
| 4 | Furniture and decor | 8,334 |
| 5 | Computers and accessories | 7,827 |
| 6 | Housewares | 6,964 |
| 7 | Watches and gifts | 5,991 |
| 8 | Telephony | 4,545 |
| 9 | Garden tools | 4,347 |
| 10 | Auto | 4,235 |

Watches and gifts is second by revenue but only seventh by units, because its average price is high (R$201.14).

### Q6. Which customer states bring in the revenue?

São Paulo leads with 38.3%, followed by Rio de Janeiro (13.4%) and Minas Gerais (11.7%). Together, these three states bring in 63.4% of revenue.

### Q7. Where do goods flow, from seller state to customer state?

Sellers in São Paulo supply 64.4% of all revenue. The largest flow is within São Paulo itself (R$3.62 million), followed by São Paulo to Rio de Janeiro (R$1.11 million) and São Paulo to Minas Gerais (R$0.95 million). Sellers in Paraná come second, with 9.3% of revenue.

### Q8. How big was Black Friday week against a normal week?

| Measure | Black Friday week (20–26 Nov 2017) | Normal week | Multiple |
|---|---|---|---|
| Orders | 3,008 | 1,079 | 2.79 |
| Revenue | R$407,169 | R$153,437 | 2.65 |

A normal week is the average of the eight weeks before. Black Friday itself (24 November) had 1,176 orders, more than a whole normal week.

## Customers

### Q9. How many customers each month are new, and how many are returning?

Almost all are new. In August 2018, 6,271 customers were new and 189 were returning (2.9%). The returning share rose slowly from 0.1% in January 2017 and was highest in June 2018, at 3.1%.

### Q10. What share of customers ever order again?

| Orders placed | Customers | Share of customers | Share of revenue |
|---|---|---|---|
| 1 | 93,099 | 96.88% | 94.27% |
| 2 | 2,745 | 2.86% | 4.95% |
| 3 or more | 252 | 0.26% | 0.78% |

Only 3.1% of customers ordered more than once.

### Q11. How well does each monthly cohort of new customers retain?

Very poorly. In every cohort, fewer than 1% of customers ordered again in any single later month. The highest value is 0.79%, for the January 2017 cohort 12 months later. The best result one month later is 0.72%, for the July 2018 cohort.

### Q12. How large and how valuable is each RFM customer segment?

| Segment | Customers | Share of customers | Share of revenue | Average spend |
|---|---|---|---|---|
| Active repeat | 1,255 | 1.3% | 2.5% | R$269.76 |
| Lapsed repeat | 1,658 | 1.7% | 3.1% | R$256.18 |
| Recent high spender | 14,795 | 15.5% | 29.3% | R$268.91 |
| Recent low spender | 22,118 | 23.2% | 9.1% | R$55.64 |
| Lapsed high spender | 21,159 | 22.2% | 41.9% | R$269.36 |
| Lapsed low spender | 34,435 | 36.1% | 14.1% | R$55.75 |

Lapsed high spenders are the most valuable group to win back.

## Payments

### Q13. How do customers pay?

| Payment type | Payments | Share of payments | Share of value | Average installments |
|---|---|---|---|---|
| Credit card | 76,795 | 73.9% | 78.3% | 3.5 |
| Boleto (bank slip) | 19,784 | 19.0% | 17.9% | 1.0 |
| Voucher | 5,775 | 5.6% | 2.4% | 1.0 |
| Debit card | 1,529 | 1.5% | 1.4% | 1.0 |

### Q14. Do customers use more installments on larger credit-card payments?

Yes. The average rises at every step.

| Payment value | Average installments | Paid in installments |
|---|---|---|
| Under R$50 | 1.7 | 36.6% |
| R$50 to under R$100 | 2.7 | 57.2% |
| R$100 to under R$200 | 3.8 | 78.0% |
| R$200 to under R$500 | 5.2 | 87.1% |
| R$500 to under R$1,000 | 7.0 | 92.0% |
| R$1,000 or more | 7.8 | 92.3% |

### Q15. How many orders combine two or more payment methods?

2,246 orders, or 2.3% of paid orders. All but one of them combine a credit card with a voucher.

## Delivery and satisfaction

### Q16. How long does delivery take, and how often is it late?

Delivery takes 12.6 days on average, with a median of 10.2 days. Of 96,470 delivered orders, 6,534 (6.8%) arrived late.

### Q17. How do delivery time and lateness vary by customer state?

São Paulo is fastest, at 8.8 days on average. Roraima (29.4 days), Amapá (27.2) and Amazonas (26.4) are slowest. The highest late rates are in Alagoas (21.4%) and Maranhão (17.4%). Slow does not always mean late: Amazonas is late only 2.8% of the time.

### Q18. In which months were deliveries late most often?

March 2018 (19.0%), February 2018 (14.1%) and November 2017 (12.4%), by month of purchase. The best month was June 2018, at 1.2%.

### Q19. How much does late delivery hurt the review score?

| Delivery | Average review | 1–2 stars | 5 stars |
|---|---|---|---|
| On time | 4.29 | 9.3% | 62.3% |
| Late | 2.27 | 62.4% | 16.5% |

Late orders score about 2 stars lower. This is a strong link, but it does not prove that lateness is the only cause.

### Q20. What does the review-score distribution look like?

| Stars | Orders | Share |
|---|---|---|
| 5 | 57,008 | 57.8% |
| 4 | 19,038 | 19.3% |
| 3 | 8,133 | 8.2% |
| 2 | 3,131 | 3.2% |
| 1 | 11,363 | 11.5% |

Most customers are happy, but 1 star is more common than 2 or 3 stars.

### Q21. Where do 1-star reviews come from?

| Outcome | 1-star reviews | Share of all 1-star reviews | Chance of a 1-star review |
|---|---|---|---|
| Delivered on time | 5,920 | 52.1% | 6.6% |
| Delivered late | 3,431 | 30.2% | 53.8% |
| Not delivered | 2,012 | 17.7% | 70.6% |

Late and undelivered orders are far more likely to get 1 star, but over half of all 1-star reviews are for orders that arrived on time.

## Sellers

### Q22. Who are the top 10 sellers?

| Rank | Seller | State | Orders | Revenue |
|---|---|---|---|---|
| 1 | `4869f7a5dfa277a7dca6462dcf3b52b2` | SP | 1,132 | R$229,472.63 |
| 2 | `53243585a1d6dc2643021fd1853d8905` | BA | 358 | R$222,776.05 |
| 3 | `4a3ca9315b744ce9f8e9374361493884` | SP | 1,806 | R$200,472.92 |
| 4 | `fa1c13f2614d7b5c4749cbc52fecda94` | SP | 585 | R$194,042.03 |
| 5 | `7c67e1448b00f6e969d365cea6b010ab` | SP | 982 | R$187,923.89 |
| 6 | `7e93a43ef30c4f03f38b393420bc753a` | SP | 336 | R$176,431.87 |
| 7 | `da8622b14eb17ae2831f4ac5b9dab84a` | SP | 1,314 | R$160,236.57 |
| 8 | `7a67c85e85bb2ce8582c35f2203ad736` | SP | 1,160 | R$141,745.53 |
| 9 | `1025f0e2d44d7041d6cf58b6550e0bfa` | SP | 915 | R$138,968.55 |
| 10 | `955fee9216a65b617aa5c0531780ce60` | SP | 1,287 | R$135,171.70 |

Nine of the ten are in São Paulo.

### Q23. How concentrated is revenue among sellers?

Very concentrated. The top 10% of sellers (310 of 3,095) earn 67.6% of revenue, and the top 20% earn 82.7%.

### Q24. Which sellers have more than 50 orders and an average review below 3?

| Seller | State | Orders | Revenue | Average review | Late |
|---|---|---|---|---|---|
| `1ca7077d890b907f89be8c954a02686a` | SP | 115 | R$13,341.57 | 2.33 | 16.7% |
| `2eb70248d66e0e3ef83659f71b244378` | SP | 202 | R$42,628.61 | 2.70 | 11.2% |

### Q25. What share of orders is canceled or never fulfilled?

97.02% of orders were delivered. 625 (0.63%) were canceled and 609 (0.61%) were unavailable, about 1.2% together. The remaining 1.7% were still in progress, for example shipped or invoiced.
