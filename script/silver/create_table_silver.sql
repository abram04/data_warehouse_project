/*
    Script      : create_table_silver.sql
    Description : Creates the tables of the silver layer.

    Silver rules:
      - Table structure follows the TRANSFORMATION OUTPUT, not a copy-paste of bronze
        (e.g. crm_prd_info has a cat_id column derived from prd_key,
              sales dates are DATE, not INT).
      - Bronze metadata columns (_load_id, _source_file, _ingested_at) are not carried over.
      - dwh_create_date = time the row was written to silver.
      - invalid dates (0 or not 8 digits) are set to NULL

    No PK/FK yet: they will be added once cleaning is finished.

    WARNING: this script DROPs and re-CREATEs the tables, so all table contents are lost.
    That is fine for this project because silver can be rebuilt from bronze.
*/
BEGIN;

CREATE SCHEMA IF NOT EXISTS silver;

-- =========================== CRM ===========================

DROP TABLE IF EXISTS silver.crm_cust_info;
CREATE TABLE silver.crm_cust_info (
    cst_id              INT,
    cst_key             VARCHAR(255),
    cst_first_name      VARCHAR(50),
    cst_last_name       VARCHAR(50),
    cst_marital_status  VARCHAR(50),
    cst_gender          VARCHAR(50),
    cst_create_date     DATE,
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

DROP TABLE IF EXISTS silver.crm_prd_info;
CREATE TABLE silver.crm_prd_info (
    prd_id              INT,
    cat_id              VARCHAR(50),      -- derived from prd_key, joins to erp_px_cat_g1v2.id
    prd_key             VARCHAR(255),     -- prd_key without the category prefix, joins to sales
    prd_nm              VARCHAR(255),
    prd_cost            INT,              -- NULL stays NULL (unknown != 0)
    prd_line            VARCHAR(50),
    prd_start_dt        DATE,
    prd_end_dt          DATE,
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

DROP TABLE IF EXISTS silver.crm_sales_details;
CREATE TABLE silver.crm_sales_details (
    sls_ord_num         VARCHAR(255),
    sls_prd_key         VARCHAR(255),
    sls_cust_id         INT,
    sls_order_dt        DATE,             -- INT YYYYMMDD -> DATE
    sls_ship_dt         DATE,
    sls_due_dt          DATE,
    sls_sales           INT,
    sls_quantity        INT,
    sls_price           INT,
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

-- =========================== ERP ===========================

DROP TABLE IF EXISTS silver.erp_loc_a101;
CREATE TABLE silver.erp_loc_a101 (
    cid                 VARCHAR(255),
    cntry               VARCHAR(255),
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

DROP TABLE IF EXISTS silver.erp_cust_az12;
CREATE TABLE silver.erp_cust_az12 (
    cid                 VARCHAR(255),
    bdate               DATE,
    gen                 VARCHAR(50),
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

DROP TABLE IF EXISTS silver.erp_px_cat_g1v2;
CREATE TABLE silver.erp_px_cat_g1v2 (
    id                  VARCHAR(255),
    cat                 VARCHAR(255),
    subcat              VARCHAR(255),
    maintenance         VARCHAR(50),
    dwh_create_date     TIMESTAMP DEFAULT current_timestamp
);

COMMIT;
