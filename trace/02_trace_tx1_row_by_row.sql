-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       trace/02_trace_tx1_row_by_row.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- TRANSACTION 1: 100 meter readings added ONE BY ONE (100 separate INSERT statements).
-- Each INSERT fires the statement-level trigger trg_meter_reading_rule once, so the rule check and the audit log
-- write (an autonomous commit) happen 100 times.
SET ECHO ON
ALTER SESSION SET tracefile_identifier = 'VG_TX1';
ALTER SESSION SET timed_statistics = TRUE;
ALTER SESSION SET sql_trace = TRUE;

DECLARE
    v_mid meter.meter_id%TYPE;
BEGIN
    SELECT meter_id INTO v_mid FROM meter WHERE meter_number = 'TRC-0001';
    FOR i IN 1 .. 100 LOOP
        INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
        VALUES (v_mid, DATE '2026-12-01' + i / 24, i);
    END LOOP;
    COMMIT;
END;
/

ALTER SESSION SET sql_trace = FALSE;
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';
