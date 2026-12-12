/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE FUNCTION func_is_meter_active (p_meter_id IN NUMBER) 
RETURN VARCHAR2 IS
    v_status VARCHAR2(20);
BEGIN
    SELECT status INTO v_status
    FROM METER
    WHERE meter_id = p_meter_id;
    
    IF v_status = 'ACTIVE' THEN
        RETURN 'Y';
    ELSE
        RETURN 'N';
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'N';
END;
/
