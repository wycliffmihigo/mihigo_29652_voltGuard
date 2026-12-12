-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      09_cascade_tests.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 4: demonstrate the delete rules. Every change is undone with ROLLBACK, so the data stays as loaded.

PROMPT ============================================================
PROMPT A. ON DELETE CASCADE: deleting a power reading deletes its 3 circuit readings
PROMPT ============================================================
COLUMN pid NEW_VALUE pid NOPRINT
SELECT MIN(power_reading_id) AS pid FROM power_reading;
SELECT &pid AS power_reading_id, (SELECT COUNT(*) FROM circuit_reading WHERE power_reading_id = &pid) AS circuit_rows_BEFORE FROM dual;
DELETE FROM power_reading WHERE power_reading_id = &pid;
SELECT &pid AS power_reading_id, (SELECT COUNT(*) FROM circuit_reading WHERE power_reading_id = &pid) AS circuit_rows_AFTER FROM dual;
ROLLBACK;
SELECT &pid AS power_reading_id, (SELECT COUNT(*) FROM circuit_reading WHERE power_reading_id = &pid) AS circuit_rows_after_ROLLBACK FROM dual;

PROMPT === A2. ON DELETE CASCADE: deleting the 2020 tariff version deletes its 2 price bands (5 bands in the table become 3)
SELECT COUNT(*) AS bands_in_table_BEFORE FROM tariff_band;
DELETE FROM tariff_version WHERE effective_from = DATE '2020-01-21';
SELECT COUNT(*) AS bands_in_table_AFTER FROM tariff_band;
ROLLBACK;
SELECT COUNT(*) AS bands_in_table_after_ROLLBACK FROM tariff_band;

PROMPT ============================================================
PROMPT B. ON DELETE SET NULL: deleting a customer keeps the meter, with customer_id set to NULL
PROMPT ============================================================
COLUMN cid NEW_VALUE cid NOPRINT
COLUMN mno NEW_VALUE mno NOPRINT
SELECT MAX(customer_id) AS cid FROM customer;
SELECT meter_number AS mno FROM meter WHERE customer_id = &cid;
SELECT meter_number, customer_id AS customer_id_BEFORE FROM meter WHERE meter_number = '&mno';
DELETE FROM customer WHERE customer_id = &cid;
SELECT meter_number, customer_id AS customer_id_AFTER FROM meter WHERE meter_number = '&mno';
ROLLBACK;
SELECT meter_number, customer_id AS customer_id_after_ROLLBACK FROM meter WHERE meter_number = '&mno';

PROMPT ============================================================
PROMPT C. NO ACTION (Oracle default): the delete is REJECTED while child rows exist. Expected: ORA-02292
PROMPT ============================================================
PROMPT --- C1. A meter that has readings (blocked by a foreign key to meter, here FK_METER_READING_METER; FK_POWER_READING_METER and FK_TAMPER_EVENT_METER guard it too)
DELETE FROM meter WHERE meter_number = 'VG-0001';
PROMPT --- C2. A district that has customers (FK_CUSTOMER_DISTRICT)
DELETE FROM district WHERE district_id = (SELECT MIN(district_id) FROM customer);
PROMPT --- C3. A meter reading that has a bill (FK_BILL_METER_READING)
DELETE FROM meter_reading WHERE meter_reading_id = (SELECT MIN(meter_reading_id) FROM bill);

PROMPT ============================================================
PROMPT D. Key updates: ON UPDATE CASCADE does not exist in Oracle, so changing a parent key is REJECTED. Expected: ORA-02292
PROMPT ============================================================
UPDATE district SET district_id = 999 WHERE district_id = (SELECT MIN(district_id) FROM customer);

-- How key updates are handled in Oracle (no ON UPDATE CASCADE):
-- 1. Surrogate keys (the identity numbers used by every table here) are never updated: they carry no meaning, so they never need to change.
-- 2. If a business value such as a meter number or district name must change, it is a normal column (UNIQUE, not the primary key), so an ordinary UPDATE is enough.
-- 3. If a primary key really had to change, the safe order is: insert the new parent row, UPDATE the child rows to point to it, then delete the old parent row, all in one transaction.
-- 4. Oracle rejects a direct change of a parent key that still has children (the ORA-02292 above), which protects the data.
ROLLBACK;
