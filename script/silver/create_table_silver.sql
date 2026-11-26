/*
    Script: silver_create_table.sql
    Description: This script is used to create the silver tables in the database.
*/
BEGIN;

DROP TABLE IF EXISTS silver.crm_cust_info;
CREATE TABLE silver.crm_cust_info (
    cst_id INT,
    cst_key varchar(255),
    cst_first_name varchar(50),
    cst_last_name varchar(50),
    cst_marital_status varchar(50),
    cst_gender varchar(50),
    cst_create_date date,
    dwh_create_date timestamp default current_timestamp
);

DROP TABLE IF EXISTS silver.crm_prd_info;
CREATE TABLE silver.crm_prd_info (
    prd_id INT,
    prd_key varchar(255),
    prd_nm varchar(255),
    prd_cost INT,
    prd_line varchar(50),
    prd_start_dt date,
    prd_end_dt date,
    dwh_create_date timestamp default current_timestamp
);

DROP TABLE IF EXISTS silver.crm_sales_details;
CREATE TABLE silver.crm_sales_details (
    sls_ord_num varchar(255),
    sls_prd_key varchar(255),
    sls_cust_id INT,
    sls_orderd_dt INT,
    sls_ship_dt int,
    sls_due_dt int,
    sls_sales int,
    sls_quantity int,
    sls_price int,
    dwh_create_date timestamp default current_timestamp
);


DROP TABLE IF EXISTS silver.erp_loc_a101;
CREATE TABLE silver.erp_loc_a101 (
    cid varchar(255),
    cntry varchar(255),
    dwh_create_date timestamp default current_timestamp
);

DROP TABLE IF EXISTS silver.erp_cust_az12;
CREATE TABLE silver.erp_cust_az12 (
    cid varchar(255),
    bdate date,
    gen varchar(50) ,
    dwh_create_date timestamp default current_timestamp
);

DROP TABLE IF EXISTS silver.erp_px_cat_g1v2;
CREATE TABLE silver.erp_px_cat_g1v2 (
    id varchar(255),
    cat varchar(255),
    subcat varchar(255),
    maintenance varchar(50),
    dwh_create_date timestamp default current_timestamp
);
COMMIT;