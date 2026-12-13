-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       trace/01_trace_setup.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Prepares the two traced transactions: sets the rule's test date to a Sunday and creates one test customer and meter.
SET ECHO ON
SET SERVEROUTPUT ON
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

UPDATE rule_settings SET setting_value = '2026-12-20' WHERE setting_name = 'TEST_DATE';
COMMIT;

DECLARE
    v_cust meter.customer_id%TYPE;
    v_mid  meter.meter_id%TYPE;
    v_dist district.district_id%TYPE;
    v_cat  customer_category.category_id%TYPE;
BEGIN
    SELECT MIN(district_id) INTO v_dist FROM district;
    SELECT MIN(category_id) INTO v_cat  FROM customer_category;
    proc_onboard_customer('TEST trace customer', v_dist, v_cat, 'TRC-0001', v_cust, v_mid);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Trace meter created: meter_id = ' || v_mid);
END;
/
