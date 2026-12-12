-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      06_clean.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
SET SERVEROUTPUT ON
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 8: clean the staging data. Each step records how many rows it changed in CLEAN_LOG.
-- Support table for the cleaning record (not part of the project design).
CREATE TABLE clean_log (
  step_no       NUMBER(2),
  step_name     VARCHAR2(80),
  rows_changed  NUMBER(10),
  note          VARCHAR2(200)
) TABLESPACE voltguard_data;

DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM stg_power;
  INSERT INTO clean_log VALUES (0, 'Rows in staging before cleaning', n, 'starting point');

  -- Step 1: trim leading and trailing spaces in every column.
  UPDATE stg_power
  SET    reading_date = TRIM(reading_date), reading_time = TRIM(reading_time),
         global_active_power = TRIM(global_active_power), global_reactive_power = TRIM(global_reactive_power),
         voltage = TRIM(voltage), global_intensity = TRIM(global_intensity),
         sub_metering_1 = TRIM(sub_metering_1), sub_metering_2 = TRIM(sub_metering_2), sub_metering_3 = TRIM(sub_metering_3)
  WHERE  reading_date <> TRIM(reading_date) OR reading_time <> TRIM(reading_time)
      OR global_active_power <> TRIM(global_active_power) OR global_reactive_power <> TRIM(global_reactive_power)
      OR voltage <> TRIM(voltage) OR global_intensity <> TRIM(global_intensity)
      OR sub_metering_1 <> TRIM(sub_metering_1) OR sub_metering_2 <> TRIM(sub_metering_2)
      OR sub_metering_3 <> TRIM(sub_metering_3);
  n := SQL%ROWCOUNT;
  INSERT INTO clean_log VALUES (1, 'Trim spaces', n, 'rows with at least one value that had spaces');

  -- Step 2: merge spelling variants of a number: a decimal comma (4,216) becomes a decimal point (4.216).
  -- The raw file has no text categories, so this is the only variant that can occur.
  UPDATE stg_power
  SET    global_active_power = REPLACE(global_active_power, ',', '.'),
         global_reactive_power = REPLACE(global_reactive_power, ',', '.'),
         voltage = REPLACE(voltage, ',', '.'), global_intensity = REPLACE(global_intensity, ',', '.'),
         sub_metering_1 = REPLACE(sub_metering_1, ',', '.'), sub_metering_2 = REPLACE(sub_metering_2, ',', '.'),
         sub_metering_3 = REPLACE(sub_metering_3, ',', '.')
  WHERE  global_active_power LIKE '%,%' OR global_reactive_power LIKE '%,%' OR voltage LIKE '%,%'
      OR global_intensity LIKE '%,%' OR sub_metering_1 LIKE '%,%' OR sub_metering_2 LIKE '%,%'
      OR sub_metering_3 LIKE '%,%';
  n := SQL%ROWCOUNT;
  INSERT INTO clean_log VALUES (2, 'Merge decimal-comma variants', n, 'rows written with a comma instead of a point');

  -- Step 3: the missing-value marker '?' becomes NULL (the row is kept, nothing is invented).
  UPDATE stg_power
  SET    global_active_power   = CASE WHEN global_active_power   = '?' THEN NULL ELSE global_active_power   END,
         global_reactive_power = CASE WHEN global_reactive_power = '?' THEN NULL ELSE global_reactive_power END,
         voltage               = CASE WHEN voltage               = '?' THEN NULL ELSE voltage               END,
         global_intensity      = CASE WHEN global_intensity      = '?' THEN NULL ELSE global_intensity      END,
         sub_metering_1        = CASE WHEN sub_metering_1        = '?' THEN NULL ELSE sub_metering_1        END,
         sub_metering_2        = CASE WHEN sub_metering_2        = '?' THEN NULL ELSE sub_metering_2        END,
         sub_metering_3        = CASE WHEN sub_metering_3        = '?' THEN NULL ELSE sub_metering_3        END
  WHERE  '?' IN (global_active_power, global_reactive_power, voltage, global_intensity,
                 sub_metering_1, sub_metering_2, sub_metering_3);
  n := SQL%ROWCOUNT;
  INSERT INTO clean_log VALUES (3, 'Missing marker ? set to NULL', n, 'rows with missing measurements (kept, with NULL)');

  -- Step 4: remove duplicate records (same date and time), keeping the first one.
  DELETE FROM stg_power
  WHERE  ROWID NOT IN (SELECT MIN(ROWID) FROM stg_power GROUP BY reading_date, reading_time);
  n := SQL%ROWCOUNT;
  INSERT INTO clean_log VALUES (4, 'Remove duplicate date+time rows', n, 'rows deleted');

  -- Step 5: conversion check (nothing is changed): rows whose text cannot become a date or a number.
  -- The number format is written out so the result does not depend on the computer's language settings.
  SELECT COUNT(*) INTO n
  FROM   stg_power
  WHERE  VALIDATE_CONVERSION(reading_date || ' ' || reading_time AS DATE, 'DD/MM/YYYY HH24:MI:SS') = 0
      OR VALIDATE_CONVERSION(global_active_power   AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(global_reactive_power AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(voltage               AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(global_intensity      AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(sub_metering_1        AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(sub_metering_2        AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0
      OR VALIDATE_CONVERSION(sub_metering_3        AS NUMBER, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''') = 0;
  INSERT INTO clean_log VALUES (5, 'Rows that cannot be converted to date/number', n, 'must be 0 before loading');

  SELECT COUNT(*) INTO n FROM stg_power;
  INSERT INTO clean_log VALUES (6, 'Rows in staging after cleaning', n, 'ready to load');
  COMMIT;
END;
/

-- The cleaning record (screenshot this).
COLUMN step_name FORMAT A48
COLUMN note      FORMAT A52
SELECT step_no, step_name, rows_changed, note FROM clean_log ORDER BY step_no;

-- Check: rows that still have a missing value (expected 2: the NULL rows from step 3).
SELECT COUNT(*) AS rows_with_null_power FROM stg_power WHERE global_active_power IS NULL;
