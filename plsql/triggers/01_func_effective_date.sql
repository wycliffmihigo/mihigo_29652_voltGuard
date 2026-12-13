-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/01_func_effective_date.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Returns the date the rule uses as "today": the TEST_DATE setting when the administrator has set one (testing),
-- otherwise the real date. Only the schema owner can change the setting (no one else has any privilege on it).
CREATE OR REPLACE FUNCTION func_effective_date RETURN DATE IS
    v_value rule_settings.setting_value%TYPE;
BEGIN
    SELECT setting_value
    INTO   v_value
    FROM   rule_settings
    WHERE  setting_name = 'TEST_DATE';

    IF v_value IS NULL THEN
        RETURN TRUNC(SYSDATE);
    END IF;
    RETURN TRUNC(TO_DATE(v_value, 'YYYY-MM-DD'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN TRUNC(SYSDATE);
END func_effective_date;
/
SHOW ERRORS
