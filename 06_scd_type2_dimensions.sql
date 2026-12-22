-- ============================================================================
-- 06. SLOWLY CHANGING DIMENSIONS (SCD TYPE 2) & HISTORICAL QA CHECKS
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE SCHEMA ANALYTICS;
USE WAREHOUSE ECOM_WH;

-- 1. Create SCD Type 2 Product Dimension Table
CREATE OR REPLACE TABLE DIM_PRODUCTS_SCD2 (
    product_sk NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    product_id NUMBER,
    product_name VARCHAR(100),
    category VARCHAR(100),
    unit_price NUMBER(10,2),
    stock_qty NUMBER,
    effective_start_date TIMESTAMP_NTZ,
    effective_end_date TIMESTAMP_NTZ,
    is_current BOOLEAN
);

-- 2. Initial Load from STG_PRODUCTS
INSERT INTO DIM_PRODUCTS_SCD2 (
    product_id, product_name, category, unit_price, stock_qty,
    effective_start_date, effective_end_date, is_current
)
SELECT 
    product_id,
    product_name,
    category,
    unit_price,
    stock_qty,
    CURRENT_TIMESTAMP() AS effective_start_date,
    '9999-12-31 23:59:59'::TIMESTAMP_NTZ AS effective_end_date,
    TRUE AS is_current
FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS;

-- 3. Create Stream on STG_PRODUCTS to Track Attribute Changes
USE SCHEMA STAGING;
CREATE OR REPLACE STREAM STG_PRODUCTS_STREAM ON TABLE ECOMMERCE_DB.STAGING.STG_PRODUCTS;

-- 4. Simulate Attribute Update (Price Change) & New Product Insertion
UPDATE ECOMMERCE_DB.STAGING.STG_PRODUCTS
SET unit_price = 70000.00
WHERE product_id = 201;

INSERT INTO ECOMMERCE_DB.STAGING.STG_PRODUCTS
VALUES (209, 'Webcam', 'ELECTRONICS', 3200.00, 40);

-- 5. Execute SCD Type 2 MERGE (Expire Old Row + Insert New Active Version)
USE SCHEMA ANALYTICS;

MERGE INTO ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS_SCD2 target
USING (
    SELECT 
        product_id, product_name, category, unit_price, stock_qty,
        'EXPIRE' AS merge_action
    FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS_STREAM
    WHERE METADATA$ACTION = 'INSERT'

    UNION ALL

    SELECT 
        product_id, product_name, category, unit_price, stock_qty,
        'INSERT' AS merge_action
    FROM ECOMMERCE_DB.STAGING.STG_PRODUCTS_STREAM
    WHERE METADATA$ACTION = 'INSERT'
) source
ON target.product_id = source.product_id
   AND target.is_current = TRUE
   AND source.merge_action = 'EXPIRE'
   AND (
       target.unit_price != source.unit_price OR
       target.category != source.category OR
       target.product_name != source.product_name
   )
WHEN MATCHED THEN UPDATE SET
    target.effective_end_date = CURRENT_TIMESTAMP(),
    target.is_current = FALSE
WHEN NOT MATCHED AND source.merge_action = 'INSERT' THEN INSERT (
    product_id, product_name, category, unit_price, stock_qty,
    effective_start_date, effective_end_date, is_current
) VALUES (
    source.product_id, source.product_name, source.category, source.unit_price, source.stock_qty,
    CURRENT_TIMESTAMP(), '9999-12-31 23:59:59'::TIMESTAMP_NTZ, TRUE
);

-- ----------------------------------------------------------------------------
-- 6. SCD TYPE 2 ETL QA VALIDATION CHECKS
-- ----------------------------------------------------------------------------
-- Check historical versions for Product 201 & new Product 209
SELECT * 
FROM ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS_SCD2 
WHERE product_id IN (201, 209)
ORDER BY product_id, product_sk;

-- QA Check 1: Verify no product has more than one active record (Expected: 0 rows)
SELECT product_id, COUNT(*) AS active_count
FROM ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS_SCD2
WHERE is_current = TRUE
GROUP BY product_id
HAVING COUNT(*) > 1;

-- QA Check 2: Verify no overlapping effective date intervals exist (Expected: 0 rows)
SELECT a.product_id, a.product_sk, b.product_sk
FROM ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS_SCD2 a
JOIN ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS_SCD2 b
  ON a.product_id = b.product_id
 AND a.product_sk < b.product_sk
WHERE a.effective_start_date < b.effective_end_date
  AND a.effective_end_date > b.effective_start_date;

-- Suspend warehouse after testing
ALTER WAREHOUSE ECOM_WH SUSPEND;
