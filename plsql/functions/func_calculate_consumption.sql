/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE FUNCTION func_calculate_consumption (
    p_meter_id IN NUMBER, 
    p_start_date IN DATE, 
    p_end_date IN DATE
) RETURN NUMBER IS
    v_diff NUMBER;
BEGIN
    SELECT MAX(cumulative_kwh) - MIN(cumulative_kwh) INTO v_diff
    FROM METER_READING
    WHERE meter_id = p_meter_id 
    AND reading_date BETWEEN p_start_date AND p_end_date;
    
    RETURN NVL(v_diff, 0);
EXCEPTION
    WHEN OTHERS THEN
        RETURN 0;
END;
/
