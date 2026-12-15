-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       database/security/01_roles_and_users.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Least privilege. Who can do what:
--   MIHIGO_ADMIN  (owner)  : everything, including the test date setting. The weekday/holiday triggers apply to it too.
--   VG_EMPLOYEE   (role)   : read the business tables; change data ONLY through the procedures (EXECUTE). No direct
--                            INSERT/UPDATE/DELETE, no access to the audit log or to RULE_SETTINGS.
--   VG_AUDITOR    (role)   : read the audit log, tamper events and holidays. Cannot change anything.
--   VG_CLERK  (user)  : has VG_EMPLOYEE.   VG_AUDITOR_USER (user): has VG_AUDITOR.   VG_GUEST (user): can only log in.
-- The passwords below are for this course demonstration only.
SET ECHO ON
SET LINESIZE 200
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

-- Needs CREATE ROLE and CREATE USER (the lab DBA role has them). This line must return both rows:
SELECT privilege FROM session_privs WHERE privilege IN ('CREATE ROLE', 'CREATE USER') ORDER BY privilege;

-- Start clean so the script can be run again
BEGIN
    FOR r IN (SELECT 'DROP USER ' || username || ' CASCADE' AS cmd FROM dba_users
              WHERE username IN ('VG_CLERK', 'VG_AUDITOR_USER', 'VG_GUEST')) LOOP
        EXECUTE IMMEDIATE r.cmd;
    END LOOP;
    FOR r IN (SELECT 'DROP ROLE ' || role AS cmd FROM dba_roles WHERE role IN ('VG_EMPLOYEE', 'VG_AUDITOR')) LOOP
        EXECUTE IMMEDIATE r.cmd;
    END LOOP;
END;
/

CREATE ROLE vg_employee;
CREATE ROLE vg_auditor;

-- Employees: read the business data ...
GRANT SELECT ON customer          TO vg_employee;
GRANT SELECT ON meter             TO vg_employee;
GRANT SELECT ON meter_reading     TO vg_employee;
GRANT SELECT ON bill              TO vg_employee;
GRANT SELECT ON district          TO vg_employee;
GRANT SELECT ON customer_category TO vg_employee;
GRANT SELECT ON tariff_version    TO vg_employee;
GRANT SELECT ON tariff_band       TO vg_employee;
GRANT SELECT ON holidays          TO vg_employee;
GRANT SELECT ON vw_upcoming_holidays TO vg_employee;
-- ... and change it only through the checked procedures and the package
GRANT EXECUTE ON proc_register_customer     TO vg_employee;
GRANT EXECUTE ON proc_onboard_customer      TO vg_employee;
GRANT EXECUTE ON proc_record_meter_reading  TO vg_employee;
GRANT EXECUTE ON proc_generate_bill         TO vg_employee;
GRANT EXECUTE ON pkg_voltguard_billing      TO vg_employee;
GRANT EXECUTE ON func_calc_bill_amount      TO vg_employee;
GRANT EXECUTE ON func_get_tariff_version    TO vg_employee;
GRANT EXECUTE ON func_is_meter_active       TO vg_employee;
GRANT EXECUTE ON func_is_valid_reading      TO vg_employee;
GRANT EXECUTE ON func_dml_check             TO vg_employee;
GRANT EXECUTE ON func_count_customers       TO vg_employee;

-- Auditors: read only the control data
GRANT SELECT ON rule_audit_log TO vg_auditor;
GRANT SELECT ON audit_log      TO vg_auditor;
GRANT SELECT ON tamper_event   TO vg_auditor;
GRANT SELECT ON holidays       TO vg_auditor;
GRANT SELECT ON vw_upcoming_holidays TO vg_auditor;

CREATE USER vg_clerk        IDENTIFIED BY "<your_password>";
CREATE USER vg_auditor_user IDENTIFIED BY "<your_password>";
CREATE USER vg_guest        IDENTIFIED BY "<your_password>";

GRANT CREATE SESSION TO vg_clerk;
GRANT CREATE SESSION TO vg_auditor_user;
GRANT CREATE SESSION TO vg_guest;
GRANT vg_employee TO vg_clerk;
GRANT vg_auditor  TO vg_auditor_user;
-- VG_GUEST receives nothing else: it can log in, and that is all.

-- Proof: the privileges each user ends up with
SELECT grantee, granted_role AS granted, 'ROLE' AS kind FROM dba_role_privs WHERE grantee IN ('VG_CLERK','VG_AUDITOR_USER','VG_GUEST')
UNION ALL
SELECT grantee, privilege, 'SYSTEM' FROM dba_sys_privs WHERE grantee IN ('VG_CLERK','VG_AUDITOR_USER','VG_GUEST')
ORDER BY 1, 3, 2;
