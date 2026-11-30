/*
    Script      : load_bronze.sql
    Description : Stored procedure that loads the CSV files (CRM & ERP) into the bronze layer.
    Requires    : create_etl_log.sql and create_table_bronze.sql have been run.

    Strategy    : FULL LOAD (TRUNCATE + COPY).
                  The source is a CSV snapshot without an updated_at column, so an incremental
                  load cannot be done correctly. Idempotent: running it many times gives the
                  same result.

    Logging     : every table is written to etl.etl_log (SUCCESS / FAILED), plus one batch
                  summary row with table_name = 'ALL'.

    On FAILURE:
      - All load work lives in the inner BEGIN...EXCEPTION block. If any step fails,
        EVERY change in that block is rolled back (TRUNCATEs are undone, tables are not left empty).
      - The FAILED log rows are then written and COMMITted, and only then is the error re-raised.
        Without that COMMIT the FAILED log would be rolled back too and the failure would not be recorded.
      - Consequence: the procedure must be called with CALL in AUTOCOMMIT mode
        (the default in psql/pgAdmin/DBeaver). If it is called inside a manual BEGIN ... COMMIT,
        the COMMIT inside the procedure fails with "invalid transaction termination".

    COPY notes:
      - COPY lists the source columns only; the metadata columns (_load_id, _ingested_at)
        are filled automatically via IDENTITY / DEFAULT.
      - COPY maps columns by POSITION, not by the CSV header names.

    Usage       : CALL bronze.load_bronze();
*/
CREATE OR REPLACE PROCEDURE bronze.load_bronze()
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
    RAISE NOTICE 'Start LOAD BRONZE LAYER | batch_id: %', v_batch_id;
    RAISE NOTICE '------------------------------------------';

    BEGIN
        -- 1. CRM Customer Info
        v_table := 'crm_cust_info';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.crm_cust_info RESTART IDENTITY;
        COPY bronze.crm_cust_info (
            cst_id, cst_key, cst_first_name, cst_last_name,
            cst_marital_status, cst_gender, cst_create_date
        )
        FROM '/datasets/source_crm/cust_info.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.crm_cust_info SET _source_file = 'source_crm/cust_info.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- 2. CRM Product Info
        v_table := 'crm_prd_info';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.crm_prd_info RESTART IDENTITY;
        COPY bronze.crm_prd_info (
            prd_id, prd_key, prd_nm, prd_cost, prd_line, prd_start_dt, prd_end_dt
        )
        FROM '/datasets/source_crm/prd_info.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.crm_prd_info SET _source_file = 'source_crm/prd_info.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- 3. CRM Sales Details
        v_table := 'crm_sales_details';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.crm_sales_details RESTART IDENTITY;
        COPY bronze.crm_sales_details (
            sls_ord_num, sls_prd_key, sls_cust_id, sls_order_dt, sls_ship_dt,
            sls_due_dt, sls_sales, sls_quantity, sls_price
        )
        FROM '/datasets/source_crm/sales_details.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.crm_sales_details SET _source_file = 'source_crm/sales_details.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- 4. ERP Customer AZ12
        v_table := 'erp_cust_az12';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.erp_cust_az12 RESTART IDENTITY;
        COPY bronze.erp_cust_az12 (cid, bdate, gen)
        FROM '/datasets/source_erp/CUST_AZ12.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.erp_cust_az12 SET _source_file = 'source_erp/CUST_AZ12.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- 5. ERP Location A101
        v_table := 'erp_loc_a101';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.erp_loc_a101 RESTART IDENTITY;
        COPY bronze.erp_loc_a101 (cid, cntry)
        FROM '/datasets/source_erp/LOC_A101.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.erp_loc_a101 SET _source_file = 'source_erp/LOC_A101.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

        -- 6. ERP Product Category G1V2
        v_table := 'erp_px_cat_g1v2';
        v_step_start := clock_timestamp();
        TRUNCATE TABLE bronze.erp_px_cat_g1v2 RESTART IDENTITY;
        COPY bronze.erp_px_cat_g1v2 (id, cat, subcat, maintenance)
        FROM '/datasets/source_erp/PX_CAT_G1V2.csv'
        WITH (FORMAT csv, HEADER true, DELIMITER ',', NULL '');
        GET DIAGNOSTICS v_rows = ROW_COUNT;
        UPDATE bronze.erp_px_cat_g1v2 SET _source_file = 'source_erp/PX_CAT_G1V2.csv';
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'SUCCESS', v_rows, v_step_start);
        v_total_rows := v_total_rows + v_rows;

    EXCEPTION
        WHEN OTHERS THEN
            -- At this point every change in the block above (including SUCCESS logs) has been rolled back.
            v_err_msg   := SQLERRM;
            v_err_state := SQLSTATE;
    END;

    IF v_err_msg IS NOT NULL THEN
        CALL etl.log_step(v_batch_id, 'bronze', v_table, 'FAILED', NULL, v_step_start, v_err_msg, v_err_state);
        CALL etl.log_step(v_batch_id, 'bronze', 'ALL',   'FAILED', NULL, v_batch_start,
                          'Failed on table ' || v_table || ', all bronze tables rolled back', v_err_state);
        COMMIT;   -- persist the FAILED log before re-raising the error
        RAISE EXCEPTION 'Bronze load failed on table %: % (SQLSTATE: %)', v_table, v_err_msg, v_err_state;
    END IF;

    CALL etl.log_step(v_batch_id, 'bronze', 'ALL', 'SUCCESS', v_total_rows, v_batch_start);
    RAISE NOTICE '------------------------------------------';
    RAISE NOTICE 'Finished LOAD BRONZE LAYER | batch_id: %', v_batch_id;
    RAISE NOTICE '------------------------------------------';
END;
$$;

