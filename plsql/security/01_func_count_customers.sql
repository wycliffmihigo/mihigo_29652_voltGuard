-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/security/01_func_count_customers.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- SQL injection: the only place in this project where user text could reach a dynamic SQL statement.
-- All other code uses static SQL, where PL/SQL variables are sent to the database as bind values automatically.
-- Safe version: the text is passed with USING (a bind variable), so it is always treated as DATA, never as SQL.
CREATE OR REPLACE FUNCTION func_count_customers (
    p_name IN VARCHAR2
) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM customer WHERE UPPER(customer_name) LIKE UPPER(:name)'
        INTO v_count
        USING '%' || p_name || '%';
    RETURN v_count;
END func_count_customers;
/
SHOW ERRORS
