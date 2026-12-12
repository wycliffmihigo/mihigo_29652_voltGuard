/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE FUNCTION func_get_customer_name (p_customer_id IN NUMBER) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT customer_name INTO v_name
    FROM CUSTOMER
    WHERE customer_id = p_customer_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'Unknown Customer';
    WHEN OTHERS THEN
        RETURN 'Error';
END;
/
