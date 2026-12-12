-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       functions/04_func_is_meter_active.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Purpose: VALIDATION / LOOKUP. Tells whether a meter exists and is ACTIVE (INACTIVE and TAMPERED meters are not).
-- Returns: 'Y' active, 'N' not active. Error -20131 when the meter does not exist.
CREATE OR REPLACE FUNCTION func_is_meter_active (
    p_meter_id IN meter.meter_id%TYPE
) RETURN VARCHAR2 IS
    v_status meter.status%TYPE;
BEGIN
    SELECT status
    INTO   v_status
    FROM   meter
    WHERE  meter_id = p_meter_id;

    IF v_status = 'ACTIVE' THEN
        RETURN 'Y';
    END IF;
    RETURN 'N';
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20131, 'Meter ' || p_meter_id || ' does not exist.');
END func_is_meter_active;
/
SHOW ERRORS
