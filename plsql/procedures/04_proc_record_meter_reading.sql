-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       procedures/04_proc_record_meter_reading.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task:    store a new cumulative reading for a meter. Rejects readings that go backwards (tamper rule).
-- Parameters: IN meter, kWh value, reading date; OUT the new meter_reading_id.
-- Rules:   the meter must exist and be ACTIVE; the value cannot be negative; a value lower than the previous reading
--          logs a tamper event (proc_log_tamper_event) and is rejected; an equal value is allowed (no consumption).
-- Commit:  none here, the caller commits.
-- Errors:  -20221 value missing or negative, -20222 date missing, -20223 meter not found, -20224 meter not ACTIVE,
--          -20225 tamper suspected (reading lower than the previous one), -20226 reading already exists for that time.
CREATE OR REPLACE PROCEDURE proc_record_meter_reading (
    p_meter_id       IN  meter.meter_id%TYPE,
    p_kwh            IN  meter_reading.kwh_value%TYPE,
    p_reading_date   IN  meter_reading.reading_date%TYPE,
    p_reading_id     OUT meter_reading.meter_reading_id%TYPE
) IS
    e_meter_not_active EXCEPTION;                         -- user-defined exception
    v_status    meter.status%TYPE;
    v_last_kwh  meter_reading.kwh_value%TYPE;
    v_tamper_id tamper_event.tamper_id%TYPE;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 THEN
        RAISE_APPLICATION_ERROR(-20221, 'The reading must be zero or more kWh.');
    END IF;
    IF p_reading_date IS NULL THEN
        RAISE_APPLICATION_ERROR(-20222, 'The reading date is required.');
    END IF;

    SELECT status INTO v_status FROM meter WHERE meter_id = p_meter_id;

    IF v_status <> 'ACTIVE' THEN
        RAISE e_meter_not_active;
    END IF;

    SELECT MAX(kwh_value) KEEP (DENSE_RANK LAST ORDER BY reading_date)
    INTO   v_last_kwh
    FROM   meter_reading
    WHERE  meter_id = p_meter_id
    AND    reading_date < p_reading_date;

    IF v_last_kwh IS NOT NULL AND p_kwh < v_last_kwh THEN
        proc_log_tamper_event(p_meter_id, p_kwh, v_last_kwh, v_tamper_id);
        RAISE_APPLICATION_ERROR(-20225, 'Tamper suspected: the reading ' || p_kwh || ' is lower than the previous reading '
                                        || v_last_kwh || '. Tamper event ' || v_tamper_id || ' was logged.');
    END IF;

    INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
    VALUES (p_meter_id, p_reading_date, p_kwh)
    RETURNING meter_reading_id INTO p_reading_id;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20223, 'Meter ' || p_meter_id || ' does not exist.');
    WHEN e_meter_not_active THEN
        RAISE_APPLICATION_ERROR(-20224, 'Meter ' || p_meter_id || ' is ' || v_status || ', so it cannot receive readings.');
    WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20226, 'This meter already has a reading at that date and time.');
END proc_record_meter_reading;
/
SHOW ERRORS
