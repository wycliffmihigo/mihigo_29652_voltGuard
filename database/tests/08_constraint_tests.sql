-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      08_constraint_tests.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 3: prove the constraints work. Every statement below is MEANT to fail; the Oracle error message is the proof.
-- The script keeps running after an error, so run it with F5 and screenshot the output.
-- Nothing is changed in the tables: the failed statements insert nothing, and the one successful
-- test (DEFAULT) is rolled back at the end.

PROMPT === Test 1: PRIMARY KEY. district_id 1 already exists. Expected: ORA-00001 (PK_DISTRICT)
INSERT INTO district (district_id, district_name) VALUES (1, 'Duplicate id test');

PROMPT === Test 2: FOREIGN KEY. Customer 99999 does not exist. Expected: ORA-02291 (FK_METER_CUSTOMER)
INSERT INTO meter (meter_number, customer_id) VALUES ('VG-TEST', 99999);

PROMPT === Test 3: NOT NULL. A district needs a name. Expected: ORA-01400
INSERT INTO district (district_name) VALUES (NULL);

PROMPT === Test 4: UNIQUE. Meter number VG-0001 exists. Expected: ORA-00001 (UQ_METER_METER_NUMBER)
INSERT INTO meter (meter_number, customer_id) VALUES ('VG-0001', NULL);

PROMPT === Test 5: CHECK. Power cannot be negative. Expected: ORA-02290 (CK_POWER_READING_ACTIVE_POWER_KW)
INSERT INTO power_reading (meter_id, reading_ts, active_power_kw)
VALUES ((SELECT MIN(meter_id) FROM meter), SYSDATE, -5);

PROMPT === Test 6: CHECK on a status list. LOST is not an allowed bill status. Expected: ORA-02290 (CK_BILL_STATUS)
UPDATE bill SET status = 'LOST' WHERE bill_id = (SELECT MIN(bill_id) FROM bill);

PROMPT === Test 7: CHECK on the tamper rule. A rejected reading must be LOWER than the previous one. Expected: ORA-02290
INSERT INTO tamper_event (meter_id, attempted_value, previous_value, event_time)
VALUES ((SELECT MIN(meter_id) FROM meter), 100, 50, SYSDATE);

PROMPT === Test 8: view WITH READ ONLY. Expected: ORA-42399 (cannot perform a DML operation on a read-only view)
DELETE FROM vw_customer_directory WHERE customer_id = (SELECT MIN(customer_id) FROM customer);

PROMPT === Test 9: view WITH CHECK OPTION. The view only holds ACTIVE meters. Expected: ORA-01402
INSERT INTO vw_active_meters (meter_number, status) VALUES ('VG-TEST2', 'INACTIVE');

PROMPT === Test 10: DEFAULT (this one succeeds). No status given, so Oracle fills in ACTIVE.
INSERT INTO meter (meter_number) VALUES ('VG-DEFAULT');
SELECT meter_number, status FROM meter WHERE meter_number = 'VG-DEFAULT';
ROLLBACK;
SELECT COUNT(*) AS meters_named_vg_default_after_rollback FROM meter WHERE meter_number = 'VG-DEFAULT';
