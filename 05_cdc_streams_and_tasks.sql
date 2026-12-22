-- ============================================================================
-- 05. INCREMENTAL CDC PIPELINE (SNOWFLAKE STREAMS, TASKS & MERGE)
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE SCHEMA RAW;
USE WAREHOUSE ECOM_WH;

-- 1. Create Stream on RAW.ORDERS to capture new inserts
CREATE OR REPLACE STREAM ORDERS_STREAM ON TABLE ECOMMERCE_DB.RAW.ORDERS;

-- 2. Create Automated Merge Task into ANALYTICS.FACT_ORDERS
USE SCHEMA ANALYTICS;

CREATE OR REPLACE TASK INCREMENTAL_ORDERS_TASK
    WAREHOUSE = ECOM_WH
    SCHEDULE = '60 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('ECOMMERCE_DB.RAW.ORDERS_STREAM')
AS
MERGE INTO ECOMMERCE_DB.ANALYTICS.FACT_ORDERS target
USING (
    SELECT 
        TRY_TO_NUMBER(TRIM(o.ORDER_ID)) AS order_id,
        dc.customer_sk,
        dp.product_sk,
        TRY_TO_DATE(TRIM(o.ORDER_DATE)) AS order_date,
        TRY_TO_NUMBER(TRIM(o.QUANTITY)) AS quantity,
        dp.unit_price,
        TRY_TO_DECIMAL(TRIM(o.TOTAL_AMOUNT), 10, 2) AS total_amount,
        UPPER(COALESCE(TRIM(o.ORDER_STATUS), 'PENDING')) AS order_status
    FROM ECOMMERCE_DB.RAW.ORDERS_STREAM o
    JOIN ECOMMERCE_DB.ANALYTICS.DIM_CUSTOMERS dc 
        ON TRY_TO_NUMBER(TRIM(o.CUSTOMER_ID)) = dc.customer_id
    JOIN ECOMMERCE_DB.ANALYTICS.DIM_PRODUCTS dp 
        ON TRY_TO_NUMBER(TRIM(o.PRODUCT_ID)) = dp.product_id
    WHERE o.METADATA$ACTION = 'INSERT'
      AND TRY_TO_NUMBER(TRIM(o.QUANTITY)) > 0
) source
ON target.order_id = source.order_id
WHEN MATCHED THEN UPDATE SET
    target.order_status = source.order_status,
    target.quantity = source.quantity,
    target.total_amount = source.total_amount,
    target.dw_loaded_at = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
    order_id, customer_sk, product_sk, order_date, quantity, unit_price, total_amount, order_status, dw_loaded_at
) VALUES (
    source.order_id, source.customer_sk, source.product_sk, source.order_date, source.quantity, source.unit_price, source.total_amount, source.order_status, CURRENT_TIMESTAMP()
);

-- Keep task suspended when not actively testing to preserve warehouse credits
ALTER TASK ECOMMERCE_DB.ANALYTICS.INCREMENTAL_ORDERS_TASK SUSPEND;
