/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE PROCEDURE proc_register_meter (
    p_meter_id IN NUMBER,
    p_meter_num IN VARCHAR2,
    p_customer_id IN NUMBER,
    p_install_date IN DATE,
    p_status IN VARCHAR2
) AS
BEGIN
    INSERT INTO METER (meter_id, meter_number, customer_id, installed_date, status)
    VALUES (p_meter_id, p_meter_num, p_customer_id, p_install_date, p_status);
    
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Meter registered successfully.');
EXCEPTION
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
END;
/
