-- Telco customer churn analysis (PostgreSQL)
-- Question: why are customers leaving?

-- 1. DATABASE (run once, then connect to telco)
CREATE DATABASE telco;

-- 2. TABLE (import the CSV in pgAdmin afterwards, Header on)
CREATE TABLE customers (
    customer_id text, gender text, senior_citizen integer,
    partner text, dependents text, tenure integer,
    phone_service text, multiple_lines text, internet_service text,
    online_security text, online_backup text, device_protection text,
    tech_support text, streaming_tv text, streaming_movies text,
    contract text, paperless_billing text, payment_method text,
    monthly_charges numeric, total_charges text, churn text
);

-- 3. DATA CHECKS
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT customer_id) AS unique_customers
FROM customers;

-- Blank total charges (11 rows, all with tenure 0)
SELECT customer_id, tenure, monthly_charges, total_charges
FROM customers
WHERE total_charges IS NULL OR TRIM(total_charges) = '';

-- 4. CLEAN VIEW
CREATE VIEW customers_clean AS
SELECT customer_id, gender, senior_citizen, partner, dependents,
       tenure, internet_service, tech_support, contract,
       payment_method, monthly_charges,
       COALESCE(NULLIF(TRIM(total_charges), '')::numeric, 0) AS total_charges,
       churn,
       (churn = 'Yes')::int AS churn_flag
FROM customers;

-- 5. Overall churn rate
SELECT COUNT(*) AS customers,
       ROUND(100.0 * AVG(churn_flag), 1) AS churn_pct
FROM customers_clean;

-- 6. Churn by contract
SELECT contract,
       COUNT(*) AS customers,
       ROUND(100.0 * AVG(churn_flag), 1) AS churn_pct
FROM customers_clean
GROUP BY contract
ORDER BY churn_pct DESC;

-- 7. Churn by tenure group
SELECT CASE
           WHEN tenure <= 12 THEN '0-12 months'
           WHEN tenure <= 24 THEN '13-24 months'
           WHEN tenure <= 48 THEN '25-48 months'
           ELSE '49+ months'
       END AS tenure_group,
       COUNT(*) AS customers,
       ROUND(100.0 * AVG(churn_flag), 1) AS churn_pct
FROM customers_clean
GROUP BY 1
ORDER BY MIN(tenure);

-- 8. Churn and average charge by internet service
SELECT internet_service,
       COUNT(*) AS customers,
       ROUND(100.0 * AVG(churn_flag), 1) AS churn_pct,
       ROUND(AVG(monthly_charges), 2) AS avg_monthly_charge
FROM customers_clean
GROUP BY internet_service
ORDER BY churn_pct DESC;

-- 9. Riskiest segments: contract and internet service
SELECT contract,
       internet_service,
       COUNT(*) AS customers,
       SUM(churn_flag) AS churned,
       ROUND(100.0 * AVG(churn_flag), 1) AS churn_pct
FROM customers_clean
GROUP BY contract, internet_service
ORDER BY churn_pct DESC;

-- 10. Export for Python (use the download button in pgAdmin)
SELECT * FROM customers_clean;
