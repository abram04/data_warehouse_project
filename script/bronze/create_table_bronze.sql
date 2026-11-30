/*
    Script      : create_table_bronze.sql
    Description : Creates the tables of the bronze layer.

    Bronze rules:
      - Source columns are stored AS IS (no cleaning, no deduplication).
      - Technical metadata columns are added, prefixed with "_":
          _load_id      : row arrival order (used as the dedup tie-breaker in silver)
          _source_file  : file the row came from
          _ingested_at  : time the row was loaded into bronze

    WARNING: this script DROPs and re-CREATEs the tables, so all table contents are lost.
*/
BEGIN;

CREATE SCHEMA IF NOT EXISTS bronze;

DROP TABLE IF EXISTS bronze.crm_cust_info;
CREATE TABLE bronze.crm_cust_info (
    cst_id              INT,
    cst_key             VARCHAR(255),
    cst_first_name      VARCHAR(50),
    cst_last_name       VARCHAR(50),
    cst_marital_status  VARCHAR(50),
    cst_gender          VARCHAR(50),
    cst_create_date     DATE,
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

DROP TABLE IF EXISTS bronze.crm_prd_info;
CREATE TABLE bronze.crm_prd_info (
    prd_id              INT,
    prd_key             VARCHAR(255),
    prd_nm              VARCHAR(255),
    prd_cost            INT,
    prd_line            VARCHAR(50),
    prd_start_dt        DATE,
    prd_end_dt          DATE,
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

DROP TABLE IF EXISTS bronze.crm_sales_details;
CREATE TABLE bronze.crm_sales_details (
    sls_ord_num         VARCHAR(255),
    sls_prd_key         VARCHAR(255),
    sls_cust_id         INT,
    sls_order_dt        INT,          
    sls_ship_dt         INT,
    sls_due_dt          INT,
    sls_sales           INT,
    sls_quantity        INT,
    sls_price           INT,
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

-- =========================== ERP ===========================

DROP TABLE IF EXISTS bronze.erp_loc_a101;
CREATE TABLE bronze.erp_loc_a101 (
    cid                 VARCHAR(255),
    cntry               VARCHAR(255),
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

DROP TABLE IF EXISTS bronze.erp_cust_az12;
CREATE TABLE bronze.erp_cust_az12 (
    cid                 VARCHAR(255),
    bdate               DATE,
    gen                 VARCHAR(50),
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

DROP TABLE IF EXISTS bronze.erp_px_cat_g1v2;
CREATE TABLE bronze.erp_px_cat_g1v2 (
    id                  VARCHAR(255),
    cat                 VARCHAR(255),
    subcat              VARCHAR(255),
    maintenance         VARCHAR(50),
    _load_id            BIGINT GENERATED ALWAYS AS IDENTITY,
    _source_file        TEXT,
    _ingested_at        TIMESTAMP DEFAULT clock_timestamp()
);

COMMIT;
