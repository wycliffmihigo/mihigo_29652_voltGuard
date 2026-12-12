-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       functions/03_func_is_valid_reading.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Purpose: VALIDATION. A new cumulative reading is valid when it is not lower than the meter's latest earlier reading.
--          A lower value means the meter was turned back, which is the tamper rule of the system.
-- Returns: 'Y' valid, 'N' not valid (including a missing or negative value or a missing date).
-- Called by: can be used in queries and in proc_record_meter_reading checks.
CREATE OR REPLACE FUNCTION func_is_valid_reading (
    p_meter_id     IN meter_reading.meter_id%TYPE,
    p_kwh          IN meter_reading.kwh_value%TYPE,
    p_reading_date IN meter_reading.reading_date%TYPE
) RETURN VARCHAR2 IS
    v_last_kwh meter_reading.kwh_value%TYPE;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 OR p_reading_date IS NULL THEN
        RETURN 'N';
    END IF;

    -- value of the latest reading before the new date (NULL when the meter has no earlier reading)
    SELECT MAX(kwh_value) KEEP (DENSE_RANK LAST ORDER BY reading_date)
    INTO   v_last_kwh
    FROM   meter_reading
    WHERE  meter_id = p_meter_id
    AND    reading_date < p_reading_date;

    IF v_last_kwh IS NULL OR p_kwh >= v_last_kwh THEN
        RETURN 'Y';
    END IF;
    RETURN 'N';
END func_is_valid_reading;
/
SHOW ERRORS
