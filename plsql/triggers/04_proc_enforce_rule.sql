-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/04_proc_enforce_rule.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- The rule itself, shared by all triggers: checks the day, logs the attempt, and raises a clear error when denied.
-- p_log_allowed = 'Y': an allowed attempt is logged here (simple triggers).
-- p_log_allowed = 'N': an allowed attempt is NOT logged here (the compound trigger logs it after the statement,
--                      with the number of rows).
-- Errors: -20401 weekday, -20402 public holiday.
CREATE OR REPLACE PROCEDURE proc_enforce_rule (
    p_table_name  IN VARCHAR2,
    p_operation   IN VARCHAR2,
    p_log_allowed IN VARCHAR2 DEFAULT 'Y'
) IS
    v_day     DATE := func_effective_date;
    v_check   VARCHAR2(10);
    v_holiday holidays.holiday_name%TYPE;
    v_text    VARCHAR2(60) := TO_CHAR(v_day, 'FMDay, DD Month YYYY', 'NLS_DATE_LANGUAGE=ENGLISH');
BEGIN
    v_check := func_dml_check(v_day);

    IF v_check = 'ALLOWED' THEN
        IF p_log_allowed = 'Y' THEN
            proc_log_rule_attempt(p_table_name, p_operation, 'ALLOWED', 'WEEKEND', NULL, v_day);
        END IF;
    ELSIF v_check = 'WEEKDAY' THEN
        proc_log_rule_attempt(p_table_name, p_operation, 'DENIED', 'WEEKDAY', NULL, v_day);
        RAISE_APPLICATION_ERROR(-20401, 'Action denied: ' || p_operation || ' on ' || p_table_name
            || ' is not allowed on weekdays (Monday to Friday). Today is ' || v_text
            || '. Please try again on a weekend that is not a public holiday.');
    ELSE
        SELECT holiday_name INTO v_holiday FROM holidays WHERE holiday_date = v_day;
        proc_log_rule_attempt(p_table_name, p_operation, 'DENIED', 'HOLIDAY', NULL, v_day);
        RAISE_APPLICATION_ERROR(-20402, 'Action denied: ' || p_operation || ' on ' || p_table_name
            || ' is not allowed on a public holiday. Today is ' || v_text || ' (' || v_holiday
            || '). Please try again on the next working weekend day.');
    END IF;
END proc_enforce_rule;
/
SHOW ERRORS
