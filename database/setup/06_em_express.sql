-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      06_em_express.sql
-- Run as:      SYS AS SYSDBA, connected to the container database
-- ============================================================

SET ECHO ON
SET LINESIZE 200

-- Task 5: HTTPS port for EM Express of the PDB (55 + last two digits of 29652).
ALTER SESSION SET CONTAINER = tue_29652_mihigo_voltguard_db;
EXEC DBMS_XDB_CONFIG.SETHTTPSPORT(5552);
SELECT DBMS_XDB_CONFIG.GETHTTPSPORT AS https_port FROM dual;

-- Then open https://localhost:5552/em and log in as mihigo_admin (password mihigo),
-- container tue_29652_mihigo_voltguard_db. If EM Express is not available on this Oracle version, use the
-- SQL Developer DBA panel (View > DBA) and show the same information.
