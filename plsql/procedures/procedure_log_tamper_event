CREATE OR REPLACE PROCEDURE proc_log_tamper_event (
    p_meter_id IN NUMBER,
    p_event_date IN DATE,
    p_description IN VARCHAR2
) IS
BEGIN
    INSERT INTO TAMPER_EVENT (meter_id, event_date, description)
    VALUES (p_meter_id, p_event_date, p_description);

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; 
        RAISE_APPLICATION_ERROR(-20002, 'An unexpected error occurred: ' || SQLERRM);
END;
/
