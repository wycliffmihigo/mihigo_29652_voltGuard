-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       procedures/03_proc_log_tamper_event.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task:    record a tamper attempt, mark the meter TAMPERED and write an audit line.
-- Parameters: IN meter, attempted value, previous value; OUT the new tamper_id.
-- AUTONOMOUS_TRANSACTION: this procedure commits on its own, on purpose. The reading that triggered it is rejected
-- and the caller's work is rolled back, but the evidence of the tamper attempt must survive that rollback.
-- Errors:  -20241 the event could not be logged.
CREATE OR REPLACE PROCEDURE proc_log_tamper_event (
    p_meter_id        IN  tamper_event.meter_id%TYPE,
    p_attempted_value IN  tamper_event.attempted_value%TYPE,
    p_previous_value  IN  tamper_event.previous_value%TYPE,
    p_tamper_id       OUT tamper_event.tamper_id%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO tamper_event (meter_id, attempted_value, previous_value, event_time)
    VALUES (p_meter_id, p_attempted_value, p_previous_value, SYSDATE)
    RETURNING tamper_id INTO p_tamper_id;

    UPDATE meter
    SET    status = 'TAMPERED'
    WHERE  meter_id = p_meter_id;

    INSERT INTO audit_log (table_name, action, details)
    VALUES ('TAMPER_EVENT', 'INSERT',
            SUBSTR('Meter ' || p_meter_id || ': attempted ' || p_attempted_value || ' is lower than previous ' || p_previous_value, 1, 400));

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_tamper_id := NULL;
        RAISE_APPLICATION_ERROR(-20241, 'The tamper event could not be logged: ' || SQLERRM);
END proc_log_tamper_event;
/
SHOW ERRORS
