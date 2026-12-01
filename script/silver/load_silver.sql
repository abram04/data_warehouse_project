/*
    Script      : load_silver.sql
    Description : Stored procedure that loads data from bronze into silver
                  (cleaning, standardization, deduplication).
    Requires    : create_etl_log.sql and create_table_silver.sql have been run,
                  and bronze.load_bronze() has succeeded.

    Strategy    : FULL LOAD (TRUNCATE + INSERT).
                  Idempotent: running it many times gives the same result, no duplicated data.

    Logging     : every table is written to etl.etl_log (SUCCESS / FAILED), plus one batch
                  summary row with table_name = 'ALL'. Error handling follows the same pattern as
                  load_bronze.sql (see the explanation there): call it with CALL in autocommit mode.

    Rules applied:
      - INSERT always uses a COLUMN LIST (never relies on column order).
      - Unknown / empty category values are standardized to 'n/a'.
      - Unknown numbers (e.g. prd_cost) stay NULL, they are not turned into 0.

    Status      : crm_cust_info, crm_prd_info done.
                  crm_sales_details, erp_cust_az12, erp_loc_a101, erp_px_cat_g1v2 -> TODO.

    Usage       : CALL silver.load_silver();
*/
CREATE OR REPLACE PROCEDURE silver.load_silver()
LANGUAGE plpgsql
AS $$
DECLARE
    v_batch_id    BIGINT := nextval('etl.batch_id_seq');
    v_batch_start TIMESTAMP := clock_timestamp();
    v_step_start  TIMESTAMP;
    v_table       TEXT;            -- table currently being processed (for the failure log)
    v_rows        BIGINT;
    v_total_rows  BIGINT := 0;
    v_err_msg     TEXT;
    v_err_state   TEXT;
BEGIN
    RAISE NOTICE '------------------------------------------';
    RAISE NOTICE 'Start LOAD SILVER LAYER | batch_id: %', v_batch_id;
    RAISE NOTICE '------------------------------------------';

    BEGIN
        -- =================================================================
        -- 1. CRM Customer Info
        --    - drop rows where cst_id is NULL (no identity)
        --    - dedup: one row per cst_id, keep the latest cst_create_date;
        --      on a tie, keep the row that arrived last (_load_id)
        --    - TRIM names, standardize marital status & gender
        -- =================================================================
        v_table := 'crm_cust_info';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE silver.crm_cust_info;
        INSERT INTO silver.crm_cust_info (
            cst_id, cst_key, cst_first_name, cst_last_name,
            cst_marital_status, cst_gender, cst_create_date
        )
        SELECT
            cst_id,
            cst_key,
            TRIM(cst_first_name) AS cst_first_name,
            TRIM(cst_last_name)  AS cst_last_name,
            CASE UPPER(TRIM(cst_marital_status))
                WHEN 'M' THEN 'Married'
                WHEN 'S' THEN 'Single'
                ELSE 'n/a'
            END AS cst_marital_status,
            CASE UPPER(TRIM(cst_gender))
                WHEN 'F' THEN 'Female'
                WHEN 'M' THEN 'Male'
                ELSE 'n/a'
            END AS cst_gender,
            cst_create_date
        FROM (
            SELECT *,
                   ROW_NUMBER() OVER (
                       PARTITION BY cst_id
                       ORDER BY cst_create_date DESC, _load_id DESC
                   ) AS flag_last
            FROM bronze.crm_cust_info
            WHERE cst_id IS NOT NULL
        ) AS t
        WHERE flag_last = 1;
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- =================================================================
        -- 2. CRM Product Info
        --    - split prd_key: first 5 characters -> cat_id (same format as erp_px_cat_g1v2.id),
        --      the rest -> prd_key (same format as crm_sales_details.sls_prd_key)
        --    - NULL prd_cost stays NULL
        --    - prd_end_dt in the source is invalid (earlier than start_dt),
        --      so it is recalculated: next version's start_dt - 1 day
        -- =================================================================
        v_table := 'crm_prd_info';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE silver.crm_prd_info;
        INSERT INTO silver.crm_prd_info (
            prd_id, cat_id, prd_key, prd_nm, prd_cost,
            prd_line, prd_start_dt, prd_end_dt
        )
        SELECT
            prd_id,
            REPLACE(SUBSTRING(prd_key, 1, 5), '-', '_') AS cat_id,
            SUBSTRING(prd_key, 7)                       AS prd_key,
            TRIM(prd_nm)                                AS prd_nm,
            prd_cost,
            CASE UPPER(TRIM(prd_line))
                WHEN 'M' THEN 'Mountain'
                WHEN 'R' THEN 'Road'
                WHEN 'S' THEN 'Other Sales'
                WHEN 'T' THEN 'Touring'
                ELSE 'n/a'
            END AS prd_line,
            prd_start_dt,
            -- PARTITION BY here uses the ORIGINAL bronze prd_key (full key), not the alias above
            LEAD(prd_start_dt) OVER (PARTITION BY prd_key ORDER BY prd_start_dt) - 1 AS prd_end_dt
        FROM bronze.crm_prd_info;
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- =================================================================
        -- 3. CRM Sales Details   
        -- sls_order_dt, sls_ship_dt, sls_due_dt are INT YYYYMMDD in bronze,
        -- convert to DATE, invalid dates (0 or not 8 digits) are set to NULL
        -- sls_sales is recalculated if NULL or <= 0 or inconsistent with sl
        -- sls_price is recalculated if NULL or <= 0
        -- =================================================================
        v_table := 'crm_sales_details' ;
        v_step_start := clock_timestamp();
        TRUNCATE silver.crm_sales_details;
        INSERT INTO silver.crm_sales_details (
            sls_ord_num, sls_prd_key, sls_cust_id, sls_order_dt, 
            sls_ship_dt,sls_due_dt, sls_sales, sls_quantity, sls_price
        )
        SELECT  
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,
        CASE
            WHEN sls_order_dt = 0 OR LENGTH(CAST(sls_order_dt AS TEXT )) != 8 THEN NULL
            ELSE CAST(CAST(sls_order_dt AS VARCHAR) AS DATE)
        END AS sls_order_dt,
        CASE
            WHEN sls_ship_dt = 0 OR LENGTH(CAST(sls_ship_dt AS TEXT )) != 8 THEN NULL
            ELSE CAST(CAST(sls_ship_dt AS VARCHAR) AS DATE)
        END AS sls_ship_dt,
        CASE
            WHEN sls_due_dt = 0 OR LENGTH(CAST(sls_due_dt AS TEXT )) != 8 THEN NULL
            ELSE CAST(CAST(sls_due_dt AS VARCHAR) AS DATE)
        END AS sls_due_dt,
        CASE
            WHEN sls_sales IS NULL OR sls_sales <= 0
            OR sls_sales != sls_quantity * ABS(sls_price)
                THEN sls_quantity * ABS(sls_price)
            ELSE sls_sales
        END AS sls_sales,
        sls_quantity,
        CASE
            WHEN sls_price IS NULL OR sls_price <= 0
                THEN sls_sales / NULLIF(sls_quantity, 0)
            ELSE sls_price
        END AS sls_price
        FROM bronze.crm_sales_details;
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- =================================================================
        -- 4. ERP Customer AZ12 
        --    - cid: remove 'NAS' prefix if present
        --    - bdate: if > current_date, set to NULL
        --    - gen: standardize to 'Female', 'Male', or 'n/a'
        -- =================================================================
        v_table := 'erp_cust_az12'; ;
        v_step_start := clock_timestamp();
        TRUNCATE silver.erp_cust_az12;
        INSERT INTO silver.erp_cust_az12 (
            cid, bdate, gen
        )
        SELECT 
        CASE 
            WHEN cid LIKE 'NAS%' THEN substring(cid,4, length(cid))
            ELSE cid
        END AS cid,
        CASE
            WHEN bdate > current_date THEN NULL 
            ELSE bdate
        END AS bdate,
        CASE
            WHEN UPPER(TRIM(gen)) IN ('F','FEMALE') THEN 'Female'
            WHEN UPPER(TRIM(gen)) IN ('M','MALE') THEN 'Male'
            ELSE 'n/a'
        END AS bdate
        FROM bronze.erp_cust_az12; 
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- =================================================================
        -- 5. ERP Location A101
        --    - replace '-' in cid with '' (empty string)
        --    - cntry: standardize to full country name, unknown -> 'n/a'
        -- =================================================================

        v_table := 'erp_loc_a101'; ;
        v_step_start := clock_timestamp();
        TRUNCATE silver.erp_loc_a101;
        INSERT INTO silver.erp_loc_a101 (
            cid, cntry
        )
        SELECT
        REPLACE(cid, '-', '') AS cid,
        CASE
            WHEN TRIM (cntry) = 'DE' THEN 'Germany'
            WHEN TRIM (cntry) IN ('US', 'USA') THEN 'United States'
            WHEN TRIM(cntry) = '' OR cntry IS NULL THEN 'n/a'
            ELSE TRIM(cntry)
        end AS cntry    
        FROM bronze.erp_loc_a101;
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

         -- =================================================================
        -- 6. ERP Product Cat     
        -- =================================================================
        v_table := 'erp_px_cat_g1v2'; ;
        v_step_start := clock_timestamp();
        TRUNCATE silver.erp_px_cat_g1v2;
        INSERT INTO silver.erp_px_cat_g1v2 (
        id,cat,subcat,maintenance
        ) 
        SELECT
        id,cat,subcat,maintenance
        FROM bronze.erp_px_cat_g1v2;
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;
       

    EXCEPTION
        WHEN OTHERS THEN
            -- At this point every change in the block above (including SUCCESS logs) has been rolled back.
            v_err_msg   := SQLERRM;
            v_err_state := SQLSTATE;
    END;

    IF v_err_msg IS NOT NULL THEN
        CALL etl.log_step(v_batch_id, 'silver', v_table, 'FAILED', NULL, v_step_start, v_err_msg, v_err_state);
        CALL etl.log_step(v_batch_id, 'silver', 'ALL',   'FAILED', NULL, v_batch_start,
                          'Failed on table ' || v_table || ', all silver tables rolled back', v_err_state);
        COMMIT;   -- persist the FAILED log before re-raising the error
        RAISE EXCEPTION 'Silver load failed on table %: % (SQLSTATE: %)', v_table, v_err_msg, v_err_state;
    END IF;

    CALL etl.log_step(v_batch_id, 'silver', 'ALL', 'SUCCESS', v_total_rows, v_batch_start);
    RAISE NOTICE '------------------------------------------';
    RAISE NOTICE 'Finished LOAD SILVER LAYER | batch_id: %', v_batch_id;
    RAISE NOTICE '------------------------------------------';
END;
$$;

-- Run (after bronze.load_bronze() has succeeded):
-- CALL silver.load_silver();
