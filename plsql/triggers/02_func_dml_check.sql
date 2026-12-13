-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/02_func_dml_check.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task 2: checks whether a day is a weekday or a holiday.
-- Returns 'HOLIDAY' (public holiday in the HOLIDAYS table), 'WEEKDAY' (Monday to Friday) or 'ALLOWED'.
-- Parameter: the day to check; NULL means "today" as given by func_effective_date.
-- Weekday test: the ISO week starts on Monday, so (day - first day of its ISO week) is 0 for Monday ... 4 for Friday.
-- This does not depend on the language or the regional settings of the session (the PC uses French settings).
-- Holiday test: only holidays inside the upcoming window count, that is from the checked day to the last day of the
-- NEXT calendar month. ADD_MONTHS moves 31 December to 31 January of the next year, so month and year ends work.
-- A holiday is checked before the weekday, so a holiday on a Friday is reported as HOLIDAY.
CREATE OR REPLACE FUNCTION func_dml_check (
    p_date IN DATE DEFAULT NULL
) RETURN VARCHAR2 IS
    v_day          DATE := TRUNC(NVL(p_date, func_effective_date));
    v_window_end   DATE;
    v_holidays     PLS_INTEGER;
BEGIN
    v_window_end := LAST_DAY(ADD_MONTHS(v_day, 1));

    SELECT COUNT(*)
    INTO   v_holidays
    FROM   holidays
    WHERE  holiday_date = v_day
    AND    holiday_date BETWEEN v_day AND v_window_end;

    IF v_holidays > 0 THEN
        RETURN 'HOLIDAY';
    END IF;

    IF v_day - TRUNC(v_day, 'IW') <= 4 THEN
        RETURN 'WEEKDAY';
    END IF;

    RETURN 'ALLOWED';
END func_dml_check;
/
SHOW ERRORS
