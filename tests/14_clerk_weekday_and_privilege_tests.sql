-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       tests/14_clerk_weekday_and_privilege_tests.sql
-- Run as:      VG_CLERK in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Run as VG_CLERK, after the administrator has set TEST_DATE to a Monday.
-- Shows: (1) the weekday rule blocks the employee, (2) the employee cannot change tables directly (no privilege),
-- (3) the employee cannot read the audit log or change the rule settings.
SET ECHO ON
SET SERVEROUTPUT ON
SET LINESIZE 200
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

DECLARE
    v_id   mihigo_admin.customer.customer_id%TYPE;
    v_dist mihigo_admin.district.district_id%TYPE;
    v_cat  mihigo_admin.customer_category.category_id%TYPE;
    PROCEDURE show (p_test IN VARCHAR2, p_expected IN VARCHAR2, p_actual IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_test, 52) || ' expected ' || RPAD(p_expected, 12) || ' actual ' || RPAD(p_actual, 12)
                             || CASE WHEN p_expected = p_actual THEN ' PASS' ELSE ' FAIL' END);
    END show;
BEGIN
    SELECT MIN(district_id) INTO v_dist FROM mihigo_admin.district;
    SELECT MIN(category_id) INTO v_cat  FROM mihigo_admin.customer_category;
    BEGIN
        mihigo_admin.proc_register_customer('TEST clerk weekday', v_dist, v_cat, v_id);
        show('1 weekday: procedure call denied', 'ORA-20401', 'no error');
        ROLLBACK;
    EXCEPTION WHEN OTHERS THEN
        show('1 weekday: procedure call denied', 'ORA-20401', 'ORA-' || TO_CHAR(ABS(SQLCODE), 'FM00000'));
        DBMS_OUTPUT.PUT_LINE('   message: ' || SQLERRM);
    END;
    BEGIN
        EXECUTE IMMEDIATE 'INSERT INTO mihigo_admin.customer (customer_name, district_id, category_id) VALUES (''x'', 1, 1)';
        show('2 direct INSERT into CUSTOMER blocked', 'ORA-01031', 'no error');
    EXCEPTION WHEN OTHERS THEN
        show('2 direct INSERT into CUSTOMER blocked', 'ORA-01031', 'ORA-' || TO_CHAR(ABS(SQLCODE), 'FM00000'));
    END;
    BEGIN
        EXECUTE IMMEDIATE 'DELETE FROM mihigo_admin.bill';
        show('3 direct DELETE on BILL blocked', 'ORA-01031', 'no error');
    EXCEPTION WHEN OTHERS THEN
        show('3 direct DELETE on BILL blocked', 'ORA-01031', 'ORA-' || TO_CHAR(ABS(SQLCODE), 'FM00000'));
    END;
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM mihigo_admin.rule_audit_log' INTO v_id;
        show('4 reading the audit log blocked', 'ORA-00942', 'no error');
    EXCEPTION WHEN OTHERS THEN
        show('4 reading the audit log blocked', 'ORA-00942', 'ORA-' || TO_CHAR(ABS(SQLCODE), 'FM00000'));
    END;
    BEGIN
        EXECUTE IMMEDIATE 'UPDATE mihigo_admin.rule_settings SET setting_value = NULL';
        show('5 changing the rule settings blocked', 'ORA-00942', 'no error');
    EXCEPTION WHEN OTHERS THEN
        show('5 changing the rule settings blocked', 'ORA-00942', 'ORA-' || TO_CHAR(ABS(SQLCODE), 'FM00000'));
    END;
END;
/
