-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      05_staging_load.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 7: staging table. EVERY column is text (VARCHAR2), so no row can be rejected during the load,
-- not even the rows where the raw file writes '?' for a missing value.
-- The columns follow the raw file: Date, Time, Global_active_power, Global_reactive_power, Voltage,
-- Global_intensity, Sub_metering_1, Sub_metering_2, Sub_metering_3.
CREATE TABLE stg_power (
  reading_date         VARCHAR2(30),
  reading_time         VARCHAR2(30),
  global_active_power  VARCHAR2(30),
  global_reactive_power VARCHAR2(30),
  voltage              VARCHAR2(30),
  global_intensity     VARCHAR2(30),
  sub_metering_1       VARCHAR2(30),
  sub_metering_2       VARCHAR2(30),
  sub_metering_3       VARCHAR2(30)
) TABLESPACE voltguard_data;

-- Load method: SQL Developer Import Data wizard (done by hand, not by SQL):
--   1. Connections panel > pdb_admin > Tables > right-click STG_POWER > Import Data...
--   2. File: uci_subset_500.csv   Format: Delimited   Delimiter: ;   Header: ticked   Left/right enclosure: none
--   3. Import method: Insert   Column mapping: match by Position (9 columns in the same order)
--   4. Finish. The Import Data log reports the number of rows inserted (500).

-- Checks after the import (run each one separately with F9 for a clean result grid):
-- C1. Row count (expected 500).
-- SELECT COUNT(*) AS staged_rows FROM stg_power;
-- C2. First and last record.
-- SELECT MIN(reading_date || ' ' || reading_time) AS first_row, MAX(reading_date || ' ' || reading_time) AS last_row FROM stg_power;
-- C3. Rows with a missing value (written as '?'): expected 2.
-- SELECT COUNT(*) AS rows_with_question_mark FROM stg_power WHERE global_active_power = '?';
-- C4. A few raw rows, exactly as loaded (all text).
-- SELECT * FROM stg_power FETCH FIRST 5 ROWS ONLY;
