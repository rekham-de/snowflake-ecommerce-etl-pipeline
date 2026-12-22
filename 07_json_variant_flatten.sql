-- ============================================================================
-- 07. SEMI-STRUCTURED JSON INGESTION (VARIANT & LATERAL FLATTEN)
-- ============================================================================

USE DATABASE ECOMMERCE_DB;
USE WAREHOUSE ECOM_WH;

-- 1. Create Raw JSON Table with VARIANT Data Type
CREATE OR REPLACE TABLE ECOMMERCE_DB.RAW.RAW_JSON_ORDERS (
    ingested_at TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    raw_payload VARIANT
);

-- 2. Ingest Nested JSON Order Payloads using PARSE_JSON()
INSERT INTO ECOMMERCE_DB.RAW.RAW_JSON_ORDERS (raw_payload)
SELECT PARSE_JSON('{
    "order_id": 6001,
    "order_date": "2026-12-22",
    "order_status": "DELIVERED",
    "customer": {
        "customer_id": 101,
        "city": "Bengaluru",
        "payment_method": "UPI"
    },
    "items": [
        {"product_id": 201, "quantity": 1, "unit_price": 70000.00},
        {"product_id": 202, "quantity": 2, "unit_price": 1200.00}
    ]
}');

INSERT INTO ECOMMERCE_DB.RAW.RAW_JSON_ORDERS (raw_payload)
SELECT PARSE_JSON('{
    "order_id": 6002,
    "order_date": "2026-12-22",
    "order_status": "SHIPPED",
    "customer": {
        "customer_id": 104,
        "city": "Hyderabad",
        "payment_method": "CREDIT_CARD"
    },
    "items": [
        {"product_id": 209, "quantity": 1, "unit_price": 3200.00}
    ]
}');

-- 3. Query Nested Attributes via Colon & Dot Notation
SELECT 
    raw_payload:order_id::NUMBER AS order_id,
    raw_payload:order_date::DATE AS order_date,
    raw_payload:order_status::STRING AS order_status,
    raw_payload:customer.customer_id::NUMBER AS customer_id,
    raw_payload:customer.city::STRING AS city,
    raw_payload:customer.payment_method::STRING AS payment_method,
    ARRAY_SIZE(raw_payload:items) AS total_line_items
FROM ECOMMERCE_DB.RAW.RAW_JSON_ORDERS;

-- 4. Flatten Nested 'items' Array into Structured Staging Table
CREATE OR REPLACE TABLE ECOMMERCE_DB.STAGING.STG_JSON_ORDER_ITEMS AS
SELECT 
    r.raw_payload:order_id::NUMBER AS order_id,
    r.raw_payload:customer.customer_id::NUMBER AS customer_id,
    r.raw_payload:order_date::DATE AS order_date,
    r.raw_payload:order_status::STRING AS order_status,
    r.raw_payload:customer.payment_method::STRING AS payment_method,
    item.index + 1 AS line_item_no,
    item.value:product_id::NUMBER AS product_id,
    item.value:quantity::NUMBER AS quantity,
    item.value:unit_price::NUMBER(10,2) AS unit_price,
    (item.value:quantity::NUMBER * item.value:unit_price::NUMBER(10,2)) AS line_total_amount
FROM ECOMMERCE_DB.RAW.RAW_JSON_ORDERS r,
LATERAL FLATTEN(input => r.raw_payload:items) item;

-- 5. ETL QA Check: Verify Zero Array Items Lost During Flattening (Expected: 0)
SELECT 
    (SELECT SUM(ARRAY_SIZE(raw_payload:items)) FROM ECOMMERCE_DB.RAW.RAW_JSON_ORDERS) -
    (SELECT COUNT(*) FROM ECOMMERCE_DB.STAGING.STG_JSON_ORDER_ITEMS) AS missing_flattened_items;

-- Suspend warehouse when done
ALTER WAREHOUSE ECOM_WH SUSPEND;
