-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/03_proc_log_rule_attempt.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Writes one line in RULE_AUDIT_LOG: user, date and time, table, operation, result (ALLOWED or DENIED).
-- AUTONOMOUS_TRANSACTION: the line is committed on its own. When a trigger denies an action it raises an error and
-- the user's statement is cancelled; without this pragma the log line would be cancelled with it.
CREATE OR REPLACE PROCEDURE proc_log_rule_attempt (
    p_table_name IN rule_audit_log.table_name%TYPE,
    p_operation  IN rule_audit_log.operation%TYPE,
    p_result     IN rule_audit_log.result%TYPE,
    p_reason     IN rule_audit_log.reason%TYPE,
    p_rows       IN rule_audit_log.rows_affected%TYPE,
    p_check_date IN rule_audit_log.check_date%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO rule_audit_log (username, table_name, operation, result, reason, rows_affected, check_date)
    VALUES (SYS_CONTEXT('USERENV', 'SESSION_USER'), p_table_name, p_operation, p_result, p_reason, p_rows, p_check_date);
    COMMIT;
END proc_log_rule_attempt;
/
SHOW ERRORS
