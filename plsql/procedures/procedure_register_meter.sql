/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/

CREATE OR REPLACE PROCEDURE proc_register_meter (
    p_meter_id IN NUMBER,
    p_customer_id IN NUMBER,
    p_install_date IN DATE,
    p_status IN VARCHAR2
) IS
BEGIN
    INSERT INTO METER (meter_id, customer_id, install_date, status)
    VALUES (p_meter_id, p_customer_id, p_install_date, p_status);

    COMMIT; -- Ensure the insert is saved
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20001, 'Meter ID already exists.');
    WHEN OTHERS THEN
        ROLLBACK; -- Rollback on any other error
        RAISE_APPLICATION_ERROR(-20002, 'An unexpected error occurred: ' || SQLERRM);
END;
/
