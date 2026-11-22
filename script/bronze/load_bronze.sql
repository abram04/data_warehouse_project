/*
    Load data into bronze layer tables from source csv files.
*/  

TRUNCATE TABLE bronze.crm_cust_info;
COPY bronze.crm_cust_info
FROM '/datasets/source_crm/cust_info.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

TRUNCATE TABLE bronze.crm_prd_info;
COPY bronze.crm_prd_info
FROM '/datasets/source_crm/prd_info.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

TRUNCATE TABLE bronze.crm_sales_details;
COPY bronze.crm_sales_details
FROM '/datasets/source_crm/sales_details.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

TRUNCATE TABLE bronze.erp_cust_az12;
COPY bronze.erp_cust_az12
FROM '/datasets/source_erp/CUST_AZ12.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

TRUNCATE TABLE bronze.erp_loc_a101;
COPY bronze.erp_loc_a101
FROM '/datasets/source_erp/LOC_A101.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

TRUNCATE TABLE bronze.erp_px_cat_g1v2;
COPY bronze.erp_px_cat_g1v2
FROM '/datasets/source_erp/PX_CAT_G1V2.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ','
   
);

-- ==========================================
-- Verification 
-- ==========================================
SELECT 'crm_cust_info'     AS table_name, COUNT(*) AS row_count FROM bronze.crm_cust_info
UNION ALL
SELECT 'crm_prd_info',                    COUNT(*)            FROM bronze.crm_prd_info
UNION ALL
SELECT 'crm_sales_details',               COUNT(*)            FROM bronze.crm_sales_details
UNION ALL
SELECT 'erp_cust_az12',                   COUNT(*)            FROM bronze.erp_cust_az12
UNION ALL
SELECT 'erp_loc_a101',                    COUNT(*)            FROM bronze.erp_loc_a101
UNION ALL
SELECT 'erp_px_cat_g1v2',                 COUNT(*)            FROM bronze.erp_px_cat_g1v2;