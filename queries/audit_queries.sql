-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       queries/audit_queries.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Audit log queries. Run each with F9 and read the result grid.

-- 1. Every attempt, newest first (user, time, table, operation, result, reason)
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, log_id, username,
       TO_CHAR(attempt_time, 'YYYY-MM-DD HH24:MI:SS') AS attempt_time,
       table_name, operation, result, reason, rows_affected, check_date
FROM   rule_audit_log
ORDER  BY log_id DESC;

-- 2. Allowed and denied attempts per user
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, username, result, COUNT(*) AS attempts
FROM   rule_audit_log
GROUP  BY username, result
ORDER  BY username, result;

-- 3. Why attempts were denied, per table
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, table_name, reason, COUNT(*) AS denied_attempts
FROM   rule_audit_log
WHERE  result = 'DENIED'
GROUP  BY table_name, reason
ORDER  BY denied_attempts DESC;

-- 4. Bulk operations: statements that changed more than one row (the compound trigger on BILL)
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, log_id, username, table_name, operation, rows_affected
FROM   rule_audit_log
WHERE  rows_affected > 1
ORDER  BY log_id DESC;

-- 5. The holidays of the upcoming month window
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, holiday_date, day_name, holiday_name FROM vw_upcoming_holidays ORDER BY holiday_date;
