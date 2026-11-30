/*
    Script      : create_etl_log.sql
    Description : Creates the "etl" schema with a single log table shared by ALL layers
                  (bronze, silver, and later gold), plus a helper procedure to write log rows.

    Why one table for every layer?
      Monitoring stays in one place: "which table did the last run fail on?",
      "how many rows were loaded yesterday?", "which table takes the longest?".

    Run ONCE at the start, before the load script of any layer (bronze, silver, gold).
    This script does NOT drop the log table, so log history survives a re-run.
*/
BEGIN;

CREATE SCHEMA IF NOT EXISTS etl;

-- One batch number per CALL of a load procedure.
CREATE SEQUENCE IF NOT EXISTS etl.batch_id_seq;

CREATE TABLE IF NOT EXISTS etl.etl_log (
    log_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_id        BIGINT       NOT NULL,     -- groups every step of a single run
    layer           VARCHAR(20)  NOT NULL,     -- 'bronze' / 'silver' / 'gold'
    table_name      VARCHAR(100) NOT NULL,     -- table name, or 'ALL' for the batch summary row
    status          VARCHAR(10)  NOT NULL CHECK (status IN ('SUCCESS', 'FAILED')),
    rows_affected   BIGINT,
    start_time      TIMESTAMP    NOT NULL,
    end_time        TIMESTAMP    NOT NULL,
    duration        INTERVAL GENERATED ALWAYS AS (end_time - start_time) STORED,
    error_message   TEXT,
    error_sqlstate  VARCHAR(5)
);

CREATE INDEX IF NOT EXISTS idx_etl_log_batch ON etl.etl_log (batch_id);
CREATE INDEX IF NOT EXISTS idx_etl_log_table ON etl.etl_log (layer, table_name, start_time DESC);

COMMIT;

-- Helper: writes one log row and prints a NOTICE to the console.
CREATE OR REPLACE PROCEDURE etl.log_step(
    p_batch_id   BIGINT,
    p_layer      TEXT,
    p_table      TEXT,
    p_status     TEXT,
    p_rows       BIGINT,
    p_start      TIMESTAMP,
    p_error      TEXT DEFAULT NULL,
    p_sqlstate   TEXT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO etl.etl_log (
        batch_id, layer, table_name, status, rows_affected,
        start_time, end_time, error_message, error_sqlstate
    )
    VALUES (
        p_batch_id, p_layer, p_table, p_status, p_rows,
        p_start, clock_timestamp(), p_error, p_sqlstate
    );

    RAISE NOTICE '[%] %.% | rows: % | duration: % %',
        p_status, p_layer, p_table, COALESCE(p_rows::text, '-'),
        clock_timestamp() - p_start,
        CASE WHEN p_error IS NOT NULL THEN ' | error: ' || p_error ELSE '' END;
END;
$$;

/*
    Example monitoring queries:

    -- Latest run of a layer
    SELECT * FROM etl.etl_log
    WHERE batch_id = (SELECT max(batch_id) FROM etl.etl_log WHERE layer = 'silver')
    ORDER BY log_id;

    -- All failures
    SELECT * FROM etl.etl_log WHERE status = 'FAILED' ORDER BY log_id DESC;

    -- Row count and duration trend per table
    SELECT layer, table_name, start_time::date, rows_affected, duration
    FROM etl.etl_log
    WHERE status = 'SUCCESS' AND table_name <> 'ALL'
    ORDER BY layer, table_name, start_time;
*/
