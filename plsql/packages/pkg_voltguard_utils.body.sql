/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE PACKAGE BODY pkg_voltguard_utils IS

    PROCEDURE proc_register_meter(p_meter_id IN NUMBER, p_customer_id IN NUMBER, p_install_date IN DATE, p_status IN VARCHAR2) IS
    BEGIN
        INSERT INTO METER (meter_id, customer_id, install_date, status)
        VALUES (p_meter_id, p_customer_id, p_install_date, p_status);
        COMMIT;
    END proc_register_meter;

    FUNCTION func_is_meter_active(p_meter_id IN NUMBER) RETURN VARCHAR2 IS
        v_status VARCHAR2(20);
    BEGIN
        SELECT status INTO v_status FROM METER WHERE meter_id = p_meter_id;
        RETURN CASE WHEN v_status = 'ACTIVE' THEN 'Y' ELSE 'N' END;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'N';
    END func_is_meter_active;

END pkg_voltguard_utils;
/
