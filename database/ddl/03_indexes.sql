-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      03_indexes.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 5: indexes, all stored in the index tablespace voltguard_idx.
-- Primary keys and unique constraints already have an index (made in 02_constraints.sql), so a foreign key
-- column that is the FIRST column of one of those indexes needs no extra index:
--   power_reading.meter_id          -> uq_power_reading_meter_ts (meter_id, reading_ts)
--   circuit_reading.power_reading_id-> pk_circuit_reading (power_reading_id, circuit_id)
--   meter_reading.meter_id          -> uq_meter_reading_meter_date (meter_id, reading_date)
--   tariff_band.tariff_version_id   -> uq_tariff_band_version_cat_min (tariff_version_id, ...)
--   bill.meter_reading_id           -> uq_bill_meter_reading_id

-- PART A: run now (foreign keys that have no index yet).
CREATE INDEX idx_customer_district_id     ON customer (district_id)           TABLESPACE voltguard_idx;  -- join customer to district
CREATE INDEX idx_customer_category_id     ON customer (category_id)           TABLESPACE voltguard_idx;  -- join customer to category
CREATE INDEX idx_meter_customer_id        ON meter (customer_id)              TABLESPACE voltguard_idx;  -- find the meters of a customer; ON DELETE SET NULL scan
CREATE INDEX idx_circuit_reading_circuit_id ON circuit_reading (circuit_id)   TABLESPACE voltguard_idx;  -- join circuit_reading to circuit
CREATE INDEX idx_tariff_band_category_id  ON tariff_band (category_id)        TABLESPACE voltguard_idx;  -- find the bands of a category
CREATE INDEX idx_bill_tariff_version_id   ON bill (tariff_version_id)         TABLESPACE voltguard_idx;  -- bills calculated with a tariff version
CREATE INDEX idx_tamper_event_meter_id    ON tamper_event (meter_id)          TABLESPACE voltguard_idx;  -- tamper history of a meter

-- Composite index: bill lists are filtered by status and sorted by issue date.
CREATE INDEX idx_bill_status_issue_date   ON bill (status, issue_date)        TABLESPACE voltguard_idx;

-- Function-based index: customers are searched without caring about upper or lower case.
CREATE INDEX idx_customer_upper_name      ON customer (UPPER(customer_name))  TABLESPACE voltguard_idx;

-- Date lookup on billing readings.
CREATE INDEX idx_meter_reading_reading_date ON meter_reading (reading_date)   TABLESPACE voltguard_idx;

-- Check: every index and where it is stored.
COLUMN index_name FORMAT A34
SELECT index_name, table_name, uniqueness, tablespace_name FROM user_indexes ORDER BY table_name, index_name;

-- ============================================================
-- PART B: run AFTER the data is loaded (07_load_tables.sql), step by step (not as part of the file run).
-- Execution plan before and after an index on voltage_v: a monitoring query looks for high-voltage minutes.
-- With only 500 rows Oracle always prefers a full scan, whatever the index. So the table statistics are set
-- to the size of the complete UCI file (2,075,259 rows) to show what the index does at real scale.
-- ============================================================
-- B1. Real column statistics, then the size of the full file.
-- EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'POWER_READING');
-- EXEC DBMS_STATS.SET_TABLE_STATS(USER, 'POWER_READING', numrows => 2075259, numblks => 14000, avgrlen => 40);

-- B2. BEFORE (select the query and press F10): expected TABLE ACCESS FULL.
-- SELECT * FROM power_reading WHERE voltage_v >= 245.5;

-- B3. Create the index (the index is for the WHERE clause above).
-- CREATE INDEX idx_power_reading_voltage_v ON power_reading (voltage_v) TABLESPACE voltguard_idx;

-- B4. AFTER (select the same query and press F10): expected INDEX RANGE SCAN on idx_power_reading_voltage_v.
-- SELECT * FROM power_reading WHERE voltage_v >= 245.5;

-- B5. Put the real statistics back.
-- EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'POWER_READING');
