End-to-End E-Commerce ETL & CDC Pipeline in Snowflake


Project Overview

An end-to-end cloud data engineering and ETL quality assurance pipeline built in Snowflake. Raw e-commerce datasets (CUSTOMERS, PRODUCTS, ORDERS) are ingested into a 3-layer Medallion Architecture (RAW → STAGING → ANALYTICS), transformed into a Star Schema, automated for incremental Change Data Capture (CDC), and validated through a comprehensive SQL reconciliation suite.

Architecture & Pipeline Flow

[CSV Files] ──▶ [@ECOM_STAGE] ──▶ [RAW Layer] ──▶ [STAGING Layer] ──▶ [ANALYTICS Layer (Star Schema)]
                                       │                                         ▲
                                       └──▶ [ORDERS_STREAM] ──▶ [MERGE Task] ───┘



Repository Structure

1. 01_raw_setup_and_ingestion.sql
	• Provisions the Snowflake virtual warehouse (ECOM_WH), database (ECOMMERCE_DB), and schemas (RAW, STAGING, ANALYTICS).
	• Configures a custom CSV file format (ECOM_CSV_FORMAT) and internal stage (@ECOM_STAGE) to load customers.csv, products.csv, and orders.csv via COPY INTO.
2. 02_staging_transformations.sql
	• Cleans and standardizes raw records into STG_CUSTOMERS, STG_PRODUCTS, and STG_ORDERS.
	• Uses CTEs, ROW_NUMBER() window functions for deduplication, safe type-casting (TRY_TO_NUMBER, TRY_TO_DATE, TRY_TO_DECIMAL), referential integrity joins, and mathematical validation (QUANTITY * UNIT_PRICE = TOTAL_AMOUNT).
3. 03_analytics_star_schema.sql
	• Models cleaned staging tables into a reporting-ready Star Schema (DIM_CUSTOMERS, DIM_PRODUCTS, and FACT_ORDERS) with generated surrogate keys (customer_sk, product_sk).
	• Includes Business Intelligence (BI) queries for net revenue by product category and top customers by spend.
4. 04_etl_qa_reconciliation.sql
	• Automated ETL testing and audit suite verifying source-to-target row counts across all layers (RAW → STAGING → ANALYTICS), primary key uniqueness, NULL constraints, orphan surrogate keys, and zero revenue variance.
5. 05_cdc_streams_and_tasks.sql
	• Implements Change Data Capture (CDC) using a Snowflake Stream (ORDERS_STREAM) on RAW.ORDERS and a scheduled Task (INCREMENTAL_ORDERS_TASK) with MERGE logic to incrementally upsert new order transactions into FACT_ORDERS.
6. **`06_scd_type2_dimensions.sql`**
   * Implements **Slowly Changing Dimensions (SCD Type 2)** on `DIM_PRODUCTS_SCD2` using Snowflake Streams and `MERGE` logic to preserve historical attribute changes (`effective_start_date`, `effective_end_date`, `is_current`), paired with active-flag and non-overlapping interval QA checks.

7. **`07_json_variant_flatten.sql`**
   * Ingests semi-structured nested JSON order payloads into a Snowflake `VARIANT` column (`RAW_JSON_ORDERS`), extracts nested attributes, explodes line-item arrays into relational rows using `LATERAL FLATTEN()`, and validates item counts against `ARRAY_SIZE()`.

Tech Stack

• Cloud Data Warehouse: Snowflake (Virtual Warehouses, Internal Stages, Streams, Tasks)
• Query & Modeling: Snowflake SQL (CTEs, Window Functions, MERGE, Star Schema)
• Data Quality & QA: Source-to-Target Reconciliation, Referential Integrity & Business Logic Audits

How to Run

1. Execute 01_raw_setup_and_ingestion.sql in a Snowflake worksheet and upload the three CSV datasets into @ECOM_STAGE before running the COPY INTO statements.
2. Run 02_staging_transformations.sql to build and validate the STAGING tables.
3. Run 03_analytics_star_schema.sql to populate the ANALYTICS Star Schema.
4. Run 04_etl_qa_reconciliation.sql to confirm all data quality and reconciliation checks pass with zero discrepancies.
5. Run 05_cdc_streams_and_tasks.sql to enable incremental CDC loading via Streams and Tasks.
6. Run 06_scd_type2_dimensions.sql to Slowly Changing Dimensions (SCD Type 2)
7. Run 07_json_variant_flatten.sql to Ingests semi-structured nested JSON order payloads into a Snowflake `VARIANT` column.

