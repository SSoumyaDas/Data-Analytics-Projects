-- Olist delivery analysis (PostgreSQL)
-- Question: do late deliveries hurt customer reviews, and where is it worst?

-- 1. DATABASE (run once, then connect to olist)
CREATE DATABASE olist;

-- 2. TABLES
-- After creating each table, import its CSV in pgAdmin (Header on, UTF8).
CREATE TABLE orders (
    order_id text,
    customer_id text,
    order_status text,
    order_purchase_timestamp timestamp,
    order_approved_at timestamp,
    order_delivered_carrier_date timestamp,
    order_delivered_customer_date timestamp,
    order_estimated_delivery_date timestamp
);

CREATE TABLE order_reviews (
    review_id text,
    order_id text,
    review_score integer,
    review_comment_title text,
    review_comment_message text,
    review_creation_date timestamp,
    review_answer_timestamp timestamp
);

CREATE TABLE customers (
    customer_id text,
    customer_unique_id text,
    customer_zip_code_prefix text,
    customer_city text,
    customer_state text
);

CREATE TABLE order_items (
    order_id text,
    order_item_id integer,
    product_id text,
    seller_id text,
    shipping_limit_date timestamp,
    price numeric,
    freight_value numeric
);

CREATE TABLE sellers (
    seller_id text,
    seller_zip_code_prefix text,
    seller_city text,
    seller_state text
);

-- 3. DATA CHECKS
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_orders
FROM orders;

SELECT COUNT(*) AS total_rows, COUNT(DISTINCT order_id) AS unique_orders
FROM order_reviews;

-- 4. CLEANING: latest review per order
CREATE VIEW latest_reviews AS
SELECT DISTINCT ON (order_id) *
FROM order_reviews
ORDER BY order_id, review_answer_timestamp DESC;

SELECT COUNT(*) FROM latest_reviews;

-- 5. Review score: late vs on time
SELECT
    CASE WHEN o.order_delivered_customer_date::date
              > o.order_estimated_delivery_date::date
         THEN 'Late' ELSE 'On time' END AS delivery,
    COUNT(*) AS orders,
    ROUND(AVG(r.review_score), 2) AS avg_score
FROM orders o
JOIN latest_reviews r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY 1;

-- 6. Late rate by customer state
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

-- 7. Time spent in each delivery stage
SELECT
    CASE WHEN order_delivered_customer_date::date
              > order_estimated_delivery_date::date
         THEN 'Late' ELSE 'On time' END AS delivery,
    ROUND(AVG(EXTRACT(EPOCH FROM
        order_delivered_carrier_date - order_purchase_timestamp) / 86400), 1)
        AS days_to_carrier,
    ROUND(AVG(EXTRACT(EPOCH FROM
        order_delivered_customer_date - order_delivered_carrier_date) / 86400), 1)
        AS days_in_transit
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY 1;

-- 8. Same-state vs cross-state orders
WITH routes AS (
    SELECT i.order_id,
           BOOL_AND(s.seller_state = c.customer_state) AS same_state
    FROM order_items i
    JOIN sellers s   ON s.seller_id = i.seller_id
    JOIN orders o    ON o.order_id = i.order_id
    JOIN customers c ON c.customer_id = o.customer_id
    GROUP BY i.order_id
)
SELECT r.same_state,
       COUNT(*) AS orders,
       ROUND(100.0 * AVG((o.order_delivered_customer_date::date
             > o.order_estimated_delivery_date::date)::int), 1) AS late_pct
FROM orders o
JOIN routes r ON r.order_id = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY r.same_state;

-- 9. Reporting view used by Power BI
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

SELECT COUNT(*), COUNT(DISTINCT order_id) FROM delivery_summary;