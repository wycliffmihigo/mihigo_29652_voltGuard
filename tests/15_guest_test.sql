-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       tests/15_guest_test.sql
-- Run as:      VG_GUEST in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Run as VG_GUEST (can log in, nothing else). Both statements must fail.
SET ECHO ON
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

SELECT COUNT(*) FROM mihigo_admin.customer;

DECLARE
    v_id NUMBER;
BEGIN
    mihigo_admin.proc_register_customer('TEST guest', 1, 1, v_id);
END;
/
