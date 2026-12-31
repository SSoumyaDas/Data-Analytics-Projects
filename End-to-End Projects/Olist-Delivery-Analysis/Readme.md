# Do late deliveries hurt customer reviews?

An end-to-end analysis of the Olist Brazilian e-commerce dataset (2016–2018) using PostgreSQL and Power BI.

![Dashboard](dashboard.png)

## 1. Business requirement
*A self-defined brief for this portfolio project.*

**Problem:** Late deliveries may be lowering customer satisfaction. The business needs to know how big the gap is and where to act first.

**Audience:** Operations and logistics managers.

**Questions**
1. Are late deliveries linked to lower review scores?
2. Which customer states have the highest late rates?
3. Which delivery stage takes the extra time?
4. Are cross-state orders late more often?

**KPIs:** total delivered orders, late delivery %, average review score, days to carrier, days in transit.

**Deliverable:** a one-page dashboard with recommendations.

**Definition of late:** the delivery date is after the estimated delivery date.

## 2. Data
Source: [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

| Table | One row is | Used for |
|---|---|---|
| orders | one order | status and delivery dates |
| order_reviews | one review of an order | review score |
| customers | one customer ID | customer state |
| order_items | one item in an order | link to seller |
| sellers | one seller | seller state |

## 3. Project flow
CSV files → PostgreSQL (load, check, clean, analyse) → SQL view → Power BI (measures, visuals) → findings

## 4. SQL: load and check
Created a database `olist`, created the five tables and imported the CSV files with pgAdmin.

- orders: 99,441 rows and 99,441 unique orders.
- order_reviews: 99,224 rows but 98,673 unique orders, so some orders have several reviews.

## 5. SQL: clean
Kept the latest review per order to avoid double counting.

```sql
CREATE VIEW latest_reviews AS
SELECT DISTINCT ON (order_id) *
FROM order_reviews
ORDER BY order_id, review_answer_timestamp DESC;
```

## 6. SQL: analyse

**Review score by delivery status**
```sql
SELECT CASE WHEN o.order_delivered_customer_date::date
               > o.order_estimated_delivery_date::date
            THEN 'Late' ELSE 'On time' END AS delivery,
       COUNT(*) AS orders,
       ROUND(AVG(r.review_score), 2) AS avg_score
FROM orders o
JOIN latest_reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY 1;
```
Result: on time 89,443 orders (4.29), late 6,381 orders (2.27).

**Late rate by state**
```sql
SELECT c.customer_state,
       COUNT(*) AS delivered_orders,
       ROUND(100.0 * AVG((o.order_delivered_customer_date::date
             > o.order_estimated_delivery_date::date)::int), 1) AS late_pct
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY late_pct DESC;
```

**Time by delivery stage**
```sql
SELECT CASE WHEN order_delivered_customer_date::date
               > order_estimated_delivery_date::date
            THEN 'Late' ELSE 'On time' END AS delivery,
       ROUND(AVG(EXTRACT(EPOCH FROM order_delivered_carrier_date
             - order_purchase_timestamp) / 86400), 1) AS days_to_carrier,
       ROUND(AVG(EXTRACT(EPOCH FROM order_delivered_customer_date
             - order_delivered_carrier_date) / 86400), 1) AS days_in_transit
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY 1;
```
Result: late 6.1 and 27.9 days, on time 3.0 and 8.0 days.

## 7. SQL: reporting view
One row per delivered order (96,470 rows, all unique). It also gives the same-state comparison.

```sql
CREATE VIEW delivery_summary AS
WITH routes AS (
    SELECT i.order_id,
           BOOL_AND(s.seller_state = c.customer_state) AS same_state
    FROM order_items i
    JOIN sellers s   ON s.seller_id = i.seller_id
    JOIN orders o    ON o.order_id = i.order_id
    JOIN customers c ON c.customer_id = o.customer_id
    GROUP BY i.order_id
)
SELECT o.order_id,
       o.order_purchase_timestamp::date AS purchase_date,
       c.customer_state,
       rt.same_state,
       (o.order_delivered_customer_date::date
          > o.order_estimated_delivery_date::date)::int AS is_late,
       EXTRACT(EPOCH FROM o.order_delivered_carrier_date
          - o.order_purchase_timestamp) / 86400 AS days_to_carrier,
       EXTRACT(EPOCH FROM o.order_delivered_customer_date
          - o.order_delivered_carrier_date) / 86400 AS days_in_transit,
       r.review_score
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
JOIN routes rt   ON rt.order_id = o.order_id
LEFT JOIN latest_reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL;
```

## 8. Power BI
Imported `delivery_summary` from PostgreSQL.

**Measures and calculated columns**
```
Total_Orders     = COUNTROWS('public delivery_summary')
Late(%)          = AVERAGE('public delivery_summary'[is_late])
Avg_Review_Score = AVERAGE('public delivery_summary'[review_score])
Delivery_Status  = IF('public delivery_summary'[is_late] = 1, "Late", "On time")
Route            = IF('public delivery_summary'[same_state] = TRUE(), "Same state", "Different state")
```

**Visuals**
- Three KPI cards: late %, total orders, average review score.
- Bar chart: top 10 states by late rate (Top N filter).
- Column chart: review score by delivery status.
- Column chart: late rate by route.
- Column chart: average days per stage by delivery status.

## 9. Key findings
- 6.77% of delivered orders were late.
- Late orders averaged a 2.3 review score, against 4.3 for on-time orders.
- Late orders spent about 28 days in transit, against 8 for on-time orders.
- Cross-state orders were late more often (8.0%) than same-state orders (4.5%).
- AL had the highest late rate (21.4%). RJ combined a high rate (12.1%) with high volume.

## 10. Recommendations
- Review carrier performance on cross-state routes, starting with RJ.
- Check whether delivery estimates are realistic for high-delay states.
- Speed up seller handover to carriers.
- Warn customers early when an order is likely to be late.

## 11. Limitations
- These are associations and do not prove cause.
- Orders without reviews are excluded from score averages.
- Some states have few orders (RR has 41), so their rates are less reliable.
- The data covers 2016–2018.
