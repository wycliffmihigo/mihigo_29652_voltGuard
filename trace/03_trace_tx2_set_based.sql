-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       trace/03_trace_tx2_set_based.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- TRANSACTION 2: the same 100 readings added with ONE set-based INSERT ... SELECT.
-- The trigger fires once for the whole statement. First the readings of transaction 1 are removed (not traced).
SET ECHO ON
DELETE FROM meter_reading WHERE meter_id = (SELECT meter_id FROM meter WHERE meter_number = 'TRC-0001');
COMMIT;

ALTER SESSION SET tracefile_identifier = 'VG_TX2';
ALTER SESSION SET timed_statistics = TRUE;
ALTER SESSION SET sql_trace = TRUE;

INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
SELECT (SELECT meter_id FROM meter WHERE meter_number = 'TRC-0001'), DATE '2026-12-01' + LEVEL / 24, LEVEL
FROM   dual
CONNECT BY LEVEL <= 100;
COMMIT;

ALTER SESSION SET sql_trace = FALSE;
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';
