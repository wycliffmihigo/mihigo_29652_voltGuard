-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/00_compile_check.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Proof that every Phase V object compiled: all rows must say VALID and the error count must be 0.
SET ECHO ON
SET LINESIZE 200
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER  BY object_type, object_name;

SELECT COUNT(*) AS invalid_objects
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
AND    status <> 'VALID';

SELECT COUNT(*) AS compile_errors
FROM   user_errors;
