-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       tests/13_clerk_weekend_test.sql
-- Run as:      VG_CLERK in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Run as VG_CLERK, after the administrator has set TEST_DATE to a Sunday (see plsql README steps).
-- Shows: an employee CAN add data through the procedure on a weekend, and the attempt is logged with the user name.
SET ECHO ON
SET SERVEROUTPUT ON
SET LINESIZE 200
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

DECLARE
    v_id   mihigo_admin.customer.customer_id%TYPE;
    v_dist mihigo_admin.district.district_id%TYPE;
    v_cat  mihigo_admin.customer_category.category_id%TYPE;
BEGIN
    SELECT MIN(district_id) INTO v_dist FROM mihigo_admin.district;
    SELECT MIN(category_id) INTO v_cat  FROM mihigo_admin.customer_category;
    mihigo_admin.proc_register_customer('TEST clerk weekend', v_dist, v_cat, v_id);
    DBMS_OUTPUT.PUT_LINE('RESULT: weekend INSERT through the procedure succeeded, new customer_id = ' || v_id);
    ROLLBACK;
END;
/
