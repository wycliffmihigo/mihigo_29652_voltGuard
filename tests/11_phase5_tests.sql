-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       tests/11_phase5_tests.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Tests every function, procedure and package item of Phase V: normal, edge-case and invalid inputs.
-- Every test is recorded in TEST_RESULTS with the EXPECTED and the ACTUAL result, so a reader can compare them.
-- For an error test, expected/actual is the Oracle error number. The script creates its own test customer and
-- meter and removes them at the end, so the real data is unchanged (the last check proves it).
SET ECHO ON
SET SERVEROUTPUT ON
SET LINESIZE 220
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

-- Removes test data left by an earlier interrupted run (does nothing when there is none).
BEGIN
    FOR m IN (SELECT meter_id FROM meter WHERE meter_number LIKE 'TST-%') LOOP
        DELETE FROM bill          WHERE meter_reading_id IN (SELECT meter_reading_id FROM meter_reading WHERE meter_id = m.meter_id);
        DELETE FROM meter_reading WHERE meter_id = m.meter_id;
        DELETE FROM tamper_event  WHERE meter_id = m.meter_id;
        DELETE FROM meter         WHERE meter_id = m.meter_id;
    END LOOP;
    DELETE FROM customer WHERE customer_name LIKE 'TEST customer%' AND customer_id NOT IN (SELECT customer_id FROM meter WHERE customer_id IS NOT NULL);
    COMMIT;
END;
/

-- Support table for the test record (not part of the design).
BEGIN EXECUTE IMMEDIATE 'DROP TABLE test_results PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
CREATE TABLE test_results (
    test_no   NUMBER(4)      NOT NULL,
    unit      VARCHAR2(60)   NOT NULL,
    test_type VARCHAR2(10)   NOT NULL,
    test_case VARCHAR2(120)  NOT NULL,
    expected  VARCHAR2(80),
    actual    VARCHAR2(80),
    result    VARCHAR2(4)    NOT NULL,
    run_at    DATE           DEFAULT SYSDATE NOT NULL
) TABLESPACE voltguard_data;

DECLARE
    v_no          PLS_INTEGER := 0;
    -- baseline counts, to prove at the end that the real data did not change
    v_bills0      PLS_INTEGER;  v_readings0 PLS_INTEGER;  v_meters0 PLS_INTEGER;
    v_customers0  PLS_INTEGER;  v_tamper0   PLS_INTEGER;
    v_n           PLS_INTEGER;  v_n2        PLS_INTEGER;
    v_cat         customer_category.category_id%TYPE;
    v_dist        district.district_id%TYPE;
    v_ver         tariff_version.tariff_version_id%TYPE;
    v_vg1         meter.meter_id%TYPE;
    v_cust        customer.customer_id%TYPE;
    v_cust2       customer.customer_id%TYPE;
    v_mid         meter.meter_id%TYPE;
    v_mid2        meter.meter_id%TYPE;
    v_r1 meter_reading.meter_reading_id%TYPE;  v_r2 meter_reading.meter_reading_id%TYPE;
    v_r5 meter_reading.meter_reading_id%TYPE;  v_r6 meter_reading.meter_reading_id%TYPE;
    v_bill        bill.bill_id%TYPE;
    v_amt         bill.total_amount%TYPE;
    v_date        DATE;
    v_created     PLS_INTEGER;  v_skipped PLS_INTEGER;
    v_d1 DATE := TRUNC(SYSDATE) - 2;
    v_d2 DATE := TRUNC(SYSDATE) - 1;
    v_d3 DATE := TRUNC(SYSDATE);
    v_d4 DATE := TRUNC(SYSDATE) + 1;
    v_text        VARCHAR2(80);
    v_dummy       meter_reading.meter_reading_id%TYPE;

    PROCEDURE t (p_unit IN VARCHAR2, p_type IN VARCHAR2, p_case IN VARCHAR2, p_expected IN VARCHAR2, p_actual IN VARCHAR2) IS
    BEGIN
        v_no := v_no + 1;
        INSERT INTO test_results (test_no, unit, test_type, test_case, expected, actual, result)
        VALUES (v_no, p_unit, p_type, p_case, p_expected, p_actual,
                CASE WHEN p_expected = p_actual OR (p_expected IS NULL AND p_actual IS NULL) THEN 'PASS' ELSE 'FAIL' END);
        COMMIT;
    END t;
BEGIN
    SELECT COUNT(*) INTO v_bills0     FROM bill;
    SELECT COUNT(*) INTO v_readings0  FROM meter_reading;
    SELECT COUNT(*) INTO v_meters0    FROM meter;
    SELECT COUNT(*) INTO v_customers0 FROM customer;
    SELECT COUNT(*) INTO v_tamper0    FROM tamper_event;
    SELECT category_id INTO v_cat  FROM customer_category WHERE category_name = 'Residential';
    SELECT MIN(district_id) INTO v_dist FROM district;
    SELECT tariff_version_id INTO v_ver FROM tariff_version WHERE effective_to IS NULL;
    SELECT meter_id INTO v_vg1 FROM meter WHERE meter_number = 'VG-0001';

    -- ===== func_calc_bill_amount (bands 0-20 at 89, 20-50 at 310, 50+ at 369) =====
    t('func_calc_bill_amount','NORMAL','10 kWh = 10 x 89','890', TO_CHAR(func_calc_bill_amount(10, v_ver, v_cat)));
    t('func_calc_bill_amount','NORMAL','60 kWh = 20x89 + 30x310 + 10x369','14770', TO_CHAR(func_calc_bill_amount(60, v_ver, v_cat)));
    t('func_calc_bill_amount','EDGE','0 kWh costs nothing','0', TO_CHAR(func_calc_bill_amount(0, v_ver, v_cat)));
    t('func_calc_bill_amount','EDGE','exactly 20 kWh (top of band 1)','1780', TO_CHAR(func_calc_bill_amount(20, v_ver, v_cat)));
    t('func_calc_bill_amount','EDGE','exactly 50 kWh (top of band 2)','11080', TO_CHAR(func_calc_bill_amount(50, v_ver, v_cat)));
    BEGIN v_amt := func_calc_bill_amount(-5, v_ver, v_cat); t('func_calc_bill_amount','INVALID','negative kWh','-20111','no error');
    EXCEPTION WHEN OTHERS THEN t('func_calc_bill_amount','INVALID','negative kWh','-20111', TO_CHAR(SQLCODE)); END;
    BEGIN v_amt := func_calc_bill_amount(10, v_ver, 99999); t('func_calc_bill_amount','INVALID','category without bands','-20112','no error');
    EXCEPTION WHEN OTHERS THEN t('func_calc_bill_amount','INVALID','category without bands','-20112', TO_CHAR(SQLCODE)); END;

    -- ===== func_get_tariff_version =====
    t('func_get_tariff_version','NORMAL','today gets the current version', TO_CHAR(v_ver), TO_CHAR(func_get_tariff_version(TRUNC(SYSDATE))));
    BEGIN v_n := func_get_tariff_version(DATE '1990-01-01'); t('func_get_tariff_version','INVALID','date before any tariff','-20102','no error');
    EXCEPTION WHEN OTHERS THEN t('func_get_tariff_version','INVALID','date before any tariff','-20102', TO_CHAR(SQLCODE)); END;
    BEGIN v_n := func_get_tariff_version(NULL); t('func_get_tariff_version','INVALID','missing date','-20101','no error');
    EXCEPTION WHEN OTHERS THEN t('func_get_tariff_version','INVALID','missing date','-20101', TO_CHAR(SQLCODE)); END;

    -- ===== func_is_meter_active =====
    t('func_is_meter_active','NORMAL','meter VG-0001 is ACTIVE','Y', func_is_meter_active(v_vg1));
    BEGIN v_text := func_is_meter_active(999999); t('func_is_meter_active','INVALID','meter that does not exist','-20131','no error');
    EXCEPTION WHEN OTHERS THEN t('func_is_meter_active','INVALID','meter that does not exist','-20131', TO_CHAR(SQLCODE)); END;

    -- ===== proc_register_customer + proc_onboard_customer (and the transaction proof) =====
    proc_onboard_customer('TEST customer one', v_dist, v_cat, 'TST-0001', v_cust, v_mid);
    COMMIT;
    SELECT COUNT(*) INTO v_n FROM meter WHERE meter_id = v_mid AND customer_id = v_cust AND meter_number = 'TST-0001';
    t('proc_onboard_customer','NORMAL','customer and meter both created','1', TO_CHAR(v_n));

    SELECT COUNT(*) INTO v_n FROM customer;
    BEGIN proc_onboard_customer('TEST customer two', v_dist, v_cat, 'VG-0001', v_cust2, v_mid2);
          t('proc_onboard_customer','INVALID','duplicate meter number','-20211','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_onboard_customer','INVALID','duplicate meter number','-20211', TO_CHAR(SQLCODE)); END;
    SELECT COUNT(*) INTO v_n2 FROM customer;
    t('proc_onboard_customer','ROLLBACK','failed onboarding leaves no customer behind (count unchanged)', TO_CHAR(v_n), TO_CHAR(v_n2));

    BEGIN proc_onboard_customer('TEST customer three', 999, v_cat, 'TST-0003', v_cust2, v_mid2);
          t('proc_onboard_customer','INVALID','district that does not exist','-20202','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_onboard_customer','INVALID','district that does not exist','-20202', TO_CHAR(SQLCODE)); END;
    BEGIN proc_register_customer('   ', v_dist, v_cat, v_cust2);
          t('proc_register_customer','INVALID','blank name','-20201','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_register_customer','INVALID','blank name','-20201', TO_CHAR(SQLCODE)); END;
    BEGIN proc_register_customer('TEST customer four', NULL, v_cat, v_cust2);
          t('proc_register_customer','INVALID','missing district','-20203','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_register_customer','INVALID','missing district','-20203', TO_CHAR(SQLCODE)); END;

    -- caller-side ROLLBACK: an uncommitted insert is discarded
    SELECT COUNT(*) INTO v_n FROM customer;
    proc_register_customer('TEST customer rollback', v_dist, v_cat, v_cust2);
    SELECT COUNT(*) INTO v_n2 FROM customer;
    ROLLBACK;
    t('proc_register_customer','NORMAL','insert is visible before the commit (count + 1)', TO_CHAR(v_n + 1), TO_CHAR(v_n2));
    SELECT COUNT(*) INTO v_n2 FROM customer;
    t('proc_register_customer','ROLLBACK','caller ROLLBACK removes the uncommitted customer', TO_CHAR(v_n), TO_CHAR(v_n2));

    -- ===== proc_record_meter_reading =====
    proc_record_meter_reading(v_mid, 100, v_d1, v_r1);  COMMIT;
    proc_record_meter_reading(v_mid, 130, v_d2, v_r2);  COMMIT;
    SELECT COUNT(*) INTO v_n FROM meter_reading WHERE meter_id = v_mid;
    t('proc_record_meter_reading','NORMAL','two increasing readings saved','2', TO_CHAR(v_n));

    BEGIN proc_record_meter_reading(v_mid, 140, v_d2, v_dummy);
          t('proc_record_meter_reading','INVALID','second reading at the same date','-20226','no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('proc_record_meter_reading','INVALID','second reading at the same date','-20226', TO_CHAR(SQLCODE)); END;
    BEGIN proc_record_meter_reading(v_mid, -1, v_d3, v_dummy);
          t('proc_record_meter_reading','INVALID','negative reading','-20221','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_record_meter_reading','INVALID','negative reading','-20221', TO_CHAR(SQLCODE)); END;
    BEGIN proc_record_meter_reading(999999, 10, v_d3, v_dummy);
          t('proc_record_meter_reading','INVALID','meter that does not exist','-20223','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_record_meter_reading','INVALID','meter that does not exist','-20223', TO_CHAR(SQLCODE)); END;

    -- tamper: a reading lower than the previous one is rejected, logged, and the meter is marked TAMPERED
    SELECT COUNT(*) INTO v_tamper0 FROM tamper_event;
    BEGIN proc_record_meter_reading(v_mid, 90, v_d3, v_dummy);
          t('proc_record_meter_reading','INVALID','reading lower than the previous one (tamper)','-20225','no error');
    EXCEPTION WHEN OTHERS THEN ROLLBACK; t('proc_record_meter_reading','INVALID','reading lower than the previous one (tamper)','-20225', TO_CHAR(SQLCODE)); END;
    SELECT COUNT(*) INTO v_n FROM tamper_event;
    t('proc_log_tamper_event','NORMAL','tamper event survives the rollback (count + 1)', TO_CHAR(v_tamper0 + 1), TO_CHAR(v_n));
    SELECT status INTO v_text FROM meter WHERE meter_id = v_mid;
    t('proc_log_tamper_event','NORMAL','meter status becomes TAMPERED','TAMPERED', v_text);
    t('func_is_meter_active','NORMAL','a TAMPERED meter is not active','N', func_is_meter_active(v_mid));
    BEGIN proc_record_meter_reading(v_mid, 200, v_d3, v_dummy);
          t('proc_record_meter_reading','INVALID','reading on a TAMPERED meter','-20224','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_record_meter_reading','INVALID','reading on a TAMPERED meter','-20224', TO_CHAR(SQLCODE)); END;

    -- func_is_valid_reading (meter has readings 100 and 130)
    t('func_is_valid_reading','NORMAL','higher than the last reading','Y', func_is_valid_reading(v_mid, 150, v_d3));
    t('func_is_valid_reading','EDGE','equal to the last reading','Y', func_is_valid_reading(v_mid, 130, v_d3));
    t('func_is_valid_reading','INVALID','lower than the last reading','N', func_is_valid_reading(v_mid, 129.9, v_d3));
    t('func_is_valid_reading','INVALID','negative value','N', func_is_valid_reading(v_mid, -1, v_d3));
    t('func_is_valid_reading','EDGE','first reading of a meter (nothing earlier)','Y', func_is_valid_reading(v_mid, 5, v_d1 - 10));

    -- restore the meter (manual step by the test) and record the edge reading: equal value is allowed
    UPDATE meter SET status = 'ACTIVE' WHERE meter_id = v_mid;  COMMIT;
    proc_record_meter_reading(v_mid, 130, v_d3, v_r5);  COMMIT;
    SELECT COUNT(*) INTO v_n FROM meter_reading WHERE meter_reading_id = v_r5;
    t('proc_record_meter_reading','EDGE','reading equal to the previous one is accepted','1', TO_CHAR(v_n));

    -- ===== proc_generate_bill =====
    v_date := NULL;
    proc_generate_bill(v_r2, v_date, v_bill, v_amt);  COMMIT;
    t('proc_generate_bill','NORMAL','30 kWh = 20x89 + 10x310', '4880', TO_CHAR(v_amt));
    t('proc_generate_bill','NORMAL','IN OUT date: NULL in, today out', TO_CHAR(TRUNC(SYSDATE),'YYYY-MM-DD'), TO_CHAR(v_date,'YYYY-MM-DD'));
    v_date := NULL;
    proc_generate_bill(v_r5, v_date, v_bill, v_amt);  COMMIT;
    t('proc_generate_bill','EDGE','zero consumption gives a zero bill','0', TO_CHAR(v_amt));
    v_date := NULL;
    BEGIN proc_generate_bill(v_r2, v_date, v_bill, v_amt);
          t('proc_generate_bill','INVALID','reading already billed','-20233','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_generate_bill','INVALID','reading already billed','-20233', TO_CHAR(SQLCODE)); END;
    BEGIN proc_generate_bill(v_r1, v_date, v_bill, v_amt);
          t('proc_generate_bill','INVALID','first reading of a meter (nothing to bill)','-20232','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_generate_bill','INVALID','first reading of a meter (nothing to bill)','-20232', TO_CHAR(SQLCODE)); END;
    BEGIN proc_generate_bill(999999999, v_date, v_bill, v_amt);
          t('proc_generate_bill','INVALID','reading that does not exist','-20231','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_generate_bill','INVALID','reading that does not exist','-20231', TO_CHAR(SQLCODE)); END;
    v_date := DATE '1990-01-01';
    BEGIN proc_generate_bill(v_r2, v_date, v_bill, v_amt);
          t('proc_generate_bill','INVALID','issue date with no tariff version','-20102','no error');
    EXCEPTION WHEN OTHERS THEN t('proc_generate_bill','INVALID','issue date with no tariff version','-20102', TO_CHAR(SQLCODE)); END;

    -- ===== package: proc_bill_all_unbilled and func_unpaid_total =====
    proc_record_meter_reading(v_mid, 160, v_d4, v_r6);  COMMIT;
    v_date := NULL;
    pkg_voltguard_billing.proc_bill_all_unbilled(v_date, v_created, v_skipped);  COMMIT;
    t('pkg_voltguard_billing.proc_bill_all_unbilled','NORMAL','one unbilled reading found, one bill created','1,0', v_created || ',' || v_skipped);
    v_date := NULL;
    pkg_voltguard_billing.proc_bill_all_unbilled(v_date, v_created, v_skipped);  COMMIT;
    t('pkg_voltguard_billing.proc_bill_all_unbilled','EDGE','run again: nothing left to bill','0,0', v_created || ',' || v_skipped);
    v_date := DATE '1990-01-01';
    BEGIN pkg_voltguard_billing.proc_bill_all_unbilled(v_date, v_created, v_skipped);
          t('pkg_voltguard_billing.proc_bill_all_unbilled','INVALID','issue date with no tariff version','-20301','no error');
    EXCEPTION WHEN OTHERS THEN t('pkg_voltguard_billing.proc_bill_all_unbilled','INVALID','issue date with no tariff version','-20301', TO_CHAR(SQLCODE)); END;

    t('pkg_voltguard_billing.func_unpaid_total','NORMAL','bills 4880 + 0 + 4880', '9760', TO_CHAR(pkg_voltguard_billing.func_unpaid_total(v_cust)));
    BEGIN v_n := pkg_voltguard_billing.func_unpaid_total(999999);
          t('pkg_voltguard_billing.func_unpaid_total','INVALID','customer that does not exist','-20302','no error');
    EXCEPTION WHEN OTHERS THEN t('pkg_voltguard_billing.func_unpaid_total','INVALID','customer that does not exist','-20302', TO_CHAR(SQLCODE)); END;

    -- ===== cleanup: remove the test data (children first), then prove the real data is unchanged =====
    DELETE FROM bill          WHERE meter_reading_id IN (SELECT meter_reading_id FROM meter_reading WHERE meter_id = v_mid);
    DELETE FROM meter_reading WHERE meter_id = v_mid;
    DELETE FROM tamper_event  WHERE meter_id = v_mid;
    DELETE FROM meter         WHERE meter_id = v_mid;
    DELETE FROM customer      WHERE customer_id = v_cust;
    COMMIT;
    SELECT COUNT(*) INTO v_n FROM bill;
    t('cleanup','CHECK','bills back to the starting count', TO_CHAR(v_bills0), TO_CHAR(v_n));
    SELECT COUNT(*) INTO v_n FROM meter_reading;
    t('cleanup','CHECK','meter readings back to the starting count', TO_CHAR(v_readings0), TO_CHAR(v_n));
    SELECT COUNT(*) INTO v_n FROM meter;
    t('cleanup','CHECK','meters back to the starting count', TO_CHAR(v_meters0), TO_CHAR(v_n));
    SELECT COUNT(*) INTO v_n FROM customer;
    t('cleanup','CHECK','customers back to the starting count', TO_CHAR(v_customers0), TO_CHAR(v_n));
END;
/

-- RESULT FOR THE SCREENSHOT (short): one line per test, then a summary per unit and a total.
COLUMN unit      FORMAT A44
COLUMN test_case FORMAT A60
COLUMN expected  FORMAT A10
COLUMN actual    FORMAT A10
SELECT test_no, unit, test_type AS type, expected, actual, result FROM test_results ORDER BY test_no;

SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       COUNT(*) AS tests,
       SUM(CASE WHEN result = 'PASS' THEN 1 ELSE 0 END) AS passed,
       SUM(CASE WHEN result = 'FAIL' THEN 1 ELSE 0 END) AS failed
FROM   test_results;
