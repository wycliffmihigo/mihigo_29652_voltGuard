CREATE OR REPLACE PROCEDURE proc_delete_meter (
    p_meter_id IN NUMBER
) IS
BEGIN
    DELETE FROM METER WHERE meter_id = p_meter_id;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20005, 'No meter found with the given ID.');
    END IF;

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK; 
        RAISE_APPLICATION_ERROR(-20002, 'An unexpected error occurred: ' || SQLERRM);
END;
/
