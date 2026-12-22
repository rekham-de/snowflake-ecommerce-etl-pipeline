-- ============================================================================
-- 04. END-TO-END ETL QA & DATA RECONCILIATION SUITE
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE WAREHOUSE ECOM_WH;

-- 1. End-to-End Row Count Reconciliation (RAW -> STAGING -> ANALYTICS)
SELECT 'CUSTOMERS' AS entity,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.RAW.CUSTOMERS) AS raw_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_CUSTOMERS) AS stg_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.ANALYTICS.DIM_CUSTOMERS) AS analytics_cnt
UNION ALL
SELECT 'PRODUCTS' AS entity,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.RAW.PRODUCTS) AS raw_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS) AS stg_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS) AS analytics_cnt
UNION ALL
SELECT 'ORDERS' AS entity,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.RAW.ORDERS) AS raw_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_ORDERS) AS stg_cnt,
       (SELECT COUNT(*) FROM ECOMMERCE_DB.ANALYTICS.FACT_ORDERS) AS analytics_cnt;

-- 2. Primary Key Duplicate Checks (Expected: 0 rows)
SELECT customer_id, COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_CUSTOMERS GROUP BY customer_id HAVING COUNT(*) > 1;
SELECT product_id, COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS GROUP BY product_id HAVING COUNT(*) > 1;
SELECT order_id, COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_ORDERS GROUP BY order_id HAVING COUNT(*) > 1;

-- 3. NULL Value Checks in Staging (Expected: all 0s)
SELECT 
    COUNT_IF(customer_id IS NULL) AS null_cust_id,
    COUNT_IF(customer_name IS NULL) AS null_name,
    COUNT_IF(signup_date IS NULL) AS null_signup_date
FROM ECOMMERCE_DB.STAGING.STG_CUSTOMERS;

SELECT 
    COUNT_IF(product_id IS NULL) AS null_prod_id,
    COUNT_IF(unit_price IS NULL) AS null_price
FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS;

SELECT 
    COUNT_IF(order_id IS NULL) AS null_order_id,
    COUNT_IF(order_date IS NULL) AS null_order_date,
    COUNT_IF(total_amount IS NULL) AS null_amount
FROM ECOMMERCE_DB.STAGING.STG_ORDERS;

-- 4. Business Logic & Math Accuracy Checks (Expected: 0 rows)
SELECT * FROM ECOMMERCE_DB.STAGING.STG_ORDERS WHERE is_amount_valid = FALSE;
SELECT * FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS WHERE unit_price <= 0 OR stock_qty < 0;
SELECT * FROM ECOMMERCE_DB.STAGING.STG_ORDERS WHERE quantity <= 0 OR total_amount <= 0;

-- 5. Orphan Surrogate Key Check in Fact Table (Expected: 0 rows)
SELECT * 
FROM ECOMMERCE_DB.ANALYTICS.FACT_ORDERS 
WHERE customer_sk IS NULL OR product_sk IS NULL;

-- 6. Revenue Reconciliation Check (Expected: 0.00 difference)
SELECT 
    (SELECT SUM(total_amount) FROM ECOMMERCE_DB.STAGING.STG_ORDERS) -
    (SELECT SUM(total_amount) FROM ECOMMERCE_DB.ANALYTICS.FACT_ORDERS) AS revenue_diff;
