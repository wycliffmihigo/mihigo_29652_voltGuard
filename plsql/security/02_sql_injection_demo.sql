-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/security/02_sql_injection_demo.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- DEMONSTRATION ONLY. Creates a deliberately UNSAFE copy (text glued into the SQL), attacks both versions with the
-- same input, shows the result, and DROPS the unsafe function at the end so it never stays in the database.
SET ECHO ON
SET SERVEROUTPUT ON
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user, SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

CREATE OR REPLACE FUNCTION func_count_customers_unsafe (p_name IN VARCHAR2) RETURN NUMBER IS
    v_count NUMBER;
BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM customer WHERE customer_name = ''' || p_name || ''''
        INTO v_count;
    RETURN v_count;
END func_count_customers_unsafe;
/

DECLARE
    v_attack VARCHAR2(100) := 'nobody'' OR ''1''=''1';
BEGIN
    DBMS_OUTPUT.PUT_LINE('Attack text      : ' || v_attack);
    DBMS_OUTPUT.PUT_LINE('Customers in table: ' || func_count_customers(''));
    DBMS_OUTPUT.PUT_LINE('UNSAFE version returns : ' || func_count_customers_unsafe(v_attack) || '  (injection worked: every customer counted)');
    DBMS_OUTPUT.PUT_LINE('SAFE   version returns : ' || func_count_customers(v_attack)        || '  (injection failed: the text was searched as a name)');
END;
/

DROP FUNCTION func_count_customers_unsafe;
