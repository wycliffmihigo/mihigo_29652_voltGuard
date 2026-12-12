-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      02_create_user.sql
-- Run as:      SYS AS SYSDBA, connected to the container database
-- ============================================================

SET ECHO ON
SET LINESIZE 200

-- Move into the new PDB.
ALTER SESSION SET CONTAINER = tue_29652_mihigo_voltguard_db;
SHOW CON_NAME

-- Task 2: the PDB admin user (lab-only convention: the password is the first name).
CREATE USER mihigo_admin IDENTIFIED BY mihigo;
GRANT DBA TO mihigo_admin;

SELECT username, account_status FROM dba_users WHERE username = 'MIHIGO_ADMIN';
SELECT grantee, granted_role FROM dba_role_privs WHERE grantee = 'MIHIGO_ADMIN';

-- Next: open a new SQL Developer connection with user mihigo_admin, password mihigo,
-- service name tue_29652_mihigo_voltguard_db, and run:
--   SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
--          SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
--          TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;
-- Take the screenshot of that result.
