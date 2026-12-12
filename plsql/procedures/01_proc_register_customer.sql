-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       procedures/01_proc_register_customer.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task:    add one customer. Parameters: IN name, district, category; OUT the new customer_id.
-- Commit:  none here. The caller decides (see plsql/README.md, question 5).
-- Errors:  -20201 name missing, -20202 district or category does not exist (ORA-02291),
--          -20203 district or category missing (ORA-01400), -20204 name too long (ORA-12899).
CREATE OR REPLACE PROCEDURE proc_register_customer (
    p_customer_name IN  customer.customer_name%TYPE,
    p_district_id   IN  customer.district_id%TYPE,
    p_category_id   IN  customer.category_id%TYPE,
    p_customer_id   OUT customer.customer_id%TYPE
) IS
    e_parent_missing EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_parent_missing, -2291);
    e_value_missing  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_value_missing, -1400);
    e_value_too_long EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_value_too_long, -12899);
BEGIN
    IF TRIM(p_customer_name) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20201, 'The customer name is required.');
    END IF;

    INSERT INTO customer (customer_name, district_id, category_id)
    VALUES (TRIM(p_customer_name), p_district_id, p_category_id)
    RETURNING customer_id INTO p_customer_id;
EXCEPTION
    WHEN e_parent_missing THEN
        RAISE_APPLICATION_ERROR(-20202, 'The district or the customer category does not exist.');
    WHEN e_value_missing THEN
        RAISE_APPLICATION_ERROR(-20203, 'The district and the customer category are required.');
    WHEN e_value_too_long THEN
        RAISE_APPLICATION_ERROR(-20204, 'The customer name is too long.');
END proc_register_customer;
/
SHOW ERRORS
