/*

    File: script/bronze/create_table_bronze.sql
    This SQL script creates store procedures to load data into the bronze layer of the data warehouse. 
    The procedures are designed to load data from CSV files into the corresponding tables in the bronze schema.

*/
CREATE OR REPLACE PROCEDURE bronze.load_bronze()
LANGUAGE plpgsql
AS $$
DECLARE
    v_batch_start TIMESTAMP;
    v_batch_end   TIMESTAMP;
    v_step_start  TIMESTAMP;
    v_rows        BIGINT;
BEGIN
    v_batch_start := clock_timestamp();
    RAISE NOTICE '------------------------------------------';
    RAISE NOTICE 'Mulai LOAD BRONZE LAYER (CRM & ERP)';
    RAISE NOTICE '------------------------------------------';

    -- 1. CRM Customer Info
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.crm_cust_info;
    COPY bronze.crm_cust_info
    FROM '/datasets/source_crm/cust_info.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] crm_cust_info | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    -- 2. CRM Product Info
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.crm_prd_info;
    COPY bronze.crm_prd_info
    FROM '/datasets/source_crm/prd_info.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] crm_prd_info | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    -- 3. CRM Sales Details
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.crm_sales_details;
    COPY bronze.crm_sales_details
    FROM '/datasets/source_crm/sales_details.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] crm_sales_details | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    -- 4. ERP Customer AZ12
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.erp_cust_az12;
    COPY bronze.erp_cust_az12
    FROM '/datasets/source_erp/CUST_AZ12.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] erp_cust_az12 | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    -- 5. ERP Location A101
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.erp_loc_a101;
    COPY bronze.erp_loc_a101
    FROM '/datasets/source_erp/LOC_A101.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] erp_loc_a101 | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    -- 6. ERP Product Category G1V2
    v_step_start := clock_timestamp();
    TRUNCATE TABLE bronze.erp_px_cat_g1v2;
    COPY bronze.erp_px_cat_g1v2
    FROM '/datasets/source_erp/PX_CAT_G1V2.csv'
    WITH (
        FORMAT csv,
        HEADER true,
        DELIMITER ',',
        NULL ''
    );
    GET DIAGNOSTICS v_rows = ROW_COUNT;
    RAISE NOTICE '[OK] erp_px_cat_g1v2 | rows: % | durasi: %', v_rows, (clock_timestamp() - v_step_start);

    v_batch_end := clock_timestamp();
    RAISE NOTICE '------------------------------------------';
    RAISE NOTICE 'Selesai LOAD BRONZE LAYER | Total durasi: %', (v_batch_end - v_batch_start);
    RAISE NOTICE '------------------------------------------';

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'ERROR saat load bronze: % (SQLSTATE: %)', SQLERRM, SQLSTATE;
        RAISE;
END;
$$;
CALL bronze.load_bronze();