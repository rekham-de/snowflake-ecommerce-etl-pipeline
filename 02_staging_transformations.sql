-- ============================================================================
-- 02. STAGING LAYER (DATA CLEANING, DEDUPLICATION & STANDARDIZATION)
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE SCHEMA STAGING;
USE WAREHOUSE ECOM_WH;

-- 1. Stage Customers
CREATE OR REPLACE TABLE STG_CUSTOMERS AS
WITH ranked_customers AS (
    SELECT 
        TRY_TO_NUMBER(TRIM(CUSTOMER_ID)) AS customer_id,
        INITCAP(TRIM(CUSTOMER_NAME)) AS customer_name,
        LOWER(TRIM(EMAIL)) AS email,
        INITCAP(COALESCE(TRIM(CITY), 'Unknown')) AS city,
        INITCAP(COALESCE(TRIM(STATE), 'Unknown')) AS state,
        TRY_TO_DATE(TRIM(SIGNUP_DATE)) AS signup_date,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(CUSTOMER_ID) 
            ORDER BY TRY_TO_DATE(TRIM(SIGNUP_DATE)) DESC NULLS LAST
        ) AS rn
    FROM ECOMMERCE_DB.RAW.CUSTOMERS
    WHERE CUSTOMER_ID IS NOT NULL
)
SELECT customer_id, customer_name, email, city, state, signup_date
FROM ranked_customers
WHERE rn = 1;

-- 2. Stage Products
CREATE OR REPLACE TABLE STG_PRODUCTS AS
WITH ranked_products AS (
    SELECT 
        TRY_TO_NUMBER(TRIM(PRODUCT_ID)) AS product_id,
        INITCAP(TRIM(PRODUCT_NAME)) AS product_name,
        UPPER(COALESCE(TRIM(CATEGORY), 'UNCATEGORIZED')) AS category,
        TRY_TO_DECIMAL(TRIM(UNIT_PRICE), 10, 2) AS unit_price,
        COALESCE(TRY_TO_NUMBER(TRIM(STOCK_QTY)), 0) AS stock_qty,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(PRODUCT_ID) 
            ORDER BY TRY_TO_DECIMAL(TRIM(UNIT_PRICE), 10, 2) DESC NULLS LAST
        ) AS rn
    FROM ECOMMERCE_DB.RAW.PRODUCTS
    WHERE PRODUCT_ID IS NOT NULL
      AND TRY_TO_DECIMAL(TRIM(UNIT_PRICE), 10, 2) >= 0
)
SELECT product_id, product_name, category, unit_price, stock_qty
FROM ranked_products
WHERE rn = 1;

-- 3. Stage Orders (With Referential Integrity & Math Validation)
CREATE OR REPLACE TABLE STG_ORDERS AS
WITH ranked_orders AS (
    SELECT 
        TRY_TO_NUMBER(TRIM(ORDER_ID)) AS order_id,
        TRY_TO_NUMBER(TRIM(CUSTOMER_ID)) AS customer_id,
        TRY_TO_NUMBER(TRIM(PRODUCT_ID)) AS product_id,
        TRY_TO_DATE(TRIM(ORDER_DATE)) AS order_date,
        TRY_TO_NUMBER(TRIM(QUANTITY)) AS quantity,
        TRY_TO_DECIMAL(TRIM(TOTAL_AMOUNT), 10, 2) AS raw_total_amount,
        UPPER(COALESCE(TRIM(ORDER_STATUS), 'PENDING')) AS order_status,
        ROW_NUMBER() OVER (
            PARTITION BY TRIM(ORDER_ID) 
            ORDER BY TRY_TO_DATE(TRIM(ORDER_DATE)) DESC NULLS LAST
        ) AS rn
    FROM ECOMMERCE_DB.RAW.ORDERS
    WHERE ORDER_ID IS NOT NULL
      AND TRY_TO_NUMBER(TRIM(QUANTITY)) > 0
)
SELECT 
    ro.order_id,
    ro.customer_id,
    ro.product_id,
    ro.order_date,
    ro.quantity,
    p.unit_price,
    ro.raw_total_amount AS total_amount,
    CASE 
        WHEN ro.raw_total_amount = (ro.quantity * p.unit_price) THEN TRUE 
        ELSE FALSE 
    END AS is_amount_valid,
    ro.order_status
FROM ranked_orders ro
INNER JOIN STG_CUSTOMERS c ON ro.customer_id = c.customer_id
INNER JOIN STG_PRODUCTS p ON ro.product_id = p.product_id
WHERE ro.rn = 1;
