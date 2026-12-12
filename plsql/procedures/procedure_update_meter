CREATE OR REPLACE PROCEDURE proc_update_meter (
    p_meter_id IN NUMBER,
    p_customer_id IN NUMBER,
    p_status IN VARCHAR2
) IS
BEGIN
    UPDATE METER
    SET customer_id = p_customer_id,
        status = p_status
    WHERE meter_id = p_meter_id;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20003, 'No meter found with the given ID.');
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; 
        RAISE_APPLICATION_ERROR(-20002, 'An unexpected error occurred: ' || SQLERRM);
END;
/
