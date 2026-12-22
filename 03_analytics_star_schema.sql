-- ============================================================================
-- 03. ANALYTICS LAYER (STAR SCHEMA: DIMENSIONS & FACT TABLE)
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE SCHEMA ANALYTICS;
USE WAREHOUSE ECOM_WH;

-- 1. Customer Dimension
CREATE OR REPLACE TABLE DIM_CUSTOMERS AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY customer_id) AS customer_sk,
    customer_id,
    customer_name,
    email,
    city,
    state,
    signup_date,
    CURRENT_TIMESTAMP() AS dw_loaded_at
FROM ECOMMERCE_DB.STAGING.STG_CUSTOMERS;

-- 2. Product Dimension
CREATE OR REPLACE TABLE DIM_PRODUCTS AS
SELECT 
    ROW_NUMBER() OVER (ORDER BY product_id) AS product_sk,
    product_id,
    product_name,
    category,
    unit_price,
    stock_qty,
    CURRENT_TIMESTAMP() AS dw_loaded_at
FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS;

-- 3. Fact Orders Table
CREATE OR REPLACE TABLE FACT_ORDERS AS
SELECT 
    o.order_id,
    dc.customer_sk,
    dp.product_sk,
    o.order_date,
    o.quantity,
    o.unit_price,
    o.total_amount,
    o.order_status,
    CURRENT_TIMESTAMP() AS dw_loaded_at
FROM ECOMMERCE_DB.STAGING.STG_ORDERS o
LEFT JOIN DIM_CUSTOMERS dc ON o.customer_id = dc.customer_id
LEFT JOIN DIM_PRODUCTS dp ON o.product_id = dp.product_id;

-- 4. Sample Business Intelligence (BI) Reporting Queries
SELECT 
    dp.category,
    COUNT(fo.order_id) AS total_orders,
    SUM(fo.quantity) AS units_sold,
    SUM(fo.total_amount) AS net_revenue
FROM FACT_ORDERS fo
JOIN DIM_PRODUCTS dp ON fo.product_sk = dp.product_sk
WHERE fo.order_status != 'CANCELLED'
GROUP BY dp.category
ORDER BY net_revenue DESC;

SELECT 
    dc.customer_name,
    dc.city,
    dc.state,
    COUNT(fo.order_id) AS order_count,
    SUM(fo.total_amount) AS total_spent
FROM FACT_ORDERS fo
JOIN DIM_CUSTOMERS dc ON fo.customer_sk = dc.customer_sk
WHERE fo.order_status != 'CANCELLED'
GROUP BY dc.customer_name, dc.city, dc.state
ORDER BY total_spent DESC;
