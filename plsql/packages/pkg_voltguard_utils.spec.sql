/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
CREATE OR REPLACE PACKAGE pkg_voltguard_utils IS
    -- Procedure to register a meter
    PROCEDURE proc_register_meter(p_meter_id IN NUMBER, p_customer_id IN NUMBER, p_install_date IN DATE, p_status IN VARCHAR2);
    
    -- Function to check meter status
    FUNCTION func_is_meter_active(p_meter_id IN NUMBER) RETURN VARCHAR2;
    
    -- Constant for default status
    c_default_status CONSTANT VARCHAR2(10) := 'ACTIVE';
END pkg_voltguard_utils;
/
