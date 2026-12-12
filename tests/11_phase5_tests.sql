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
    BEGIN v_n := func_get_tariff_version(DATE '1990-01-01'); t('func_get_tariff_version','IN
