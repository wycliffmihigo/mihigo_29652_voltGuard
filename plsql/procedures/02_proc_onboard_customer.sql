-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       procedures/02_proc_onboard_customer.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task:    register a customer AND install their first meter as ONE unit: both are saved or neither is.
-- Parameters: IN name, district, category, meter number; OUT customer_id and meter_id.
-- Transaction: SAVEPOINT at the start; any failure rolls back to it, so no customer is left without its meter.
-- Commit:  none here, the caller commits.
-- Errors:  -20211 meter number already exists, -20212 meter number missing, plus the errors of proc_register_customer.
CREATE OR REPLACE PROCEDURE proc_onboard_customer (
    p_customer_name IN  customer.customer_name%TYPE,
    p_district_id   IN  customer.district_id%TYPE,
    p_category_id   IN  customer.category_id%TYPE,
    p_meter_number  IN  meter.meter_number%TYPE,
    p_customer_id   OUT customer.customer_id%TYPE,
    p_meter_id      OUT meter.meter_id%TYPE
) IS
BEGIN
    SAVEPOINT sp_onboard;

    IF TRIM(p_meter_number) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20212, 'The meter number is required.');
    END IF;

    proc_register_customer(p_customer_name, p_district_id, p_category_id, p_customer_id);

    INSERT INTO meter (meter_number, customer_id, installed_date)
    VALUES (TRIM(p_meter_number), p_customer_id, TRUNC(SYSDATE))
    RETURNING meter_id INTO p_meter_id;
EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK TO sp_onboard;
        p_customer_id := NULL;
        p_meter_id    := NULL;
        RAISE_APPLICATION_ERROR(-20211, 'The meter number ' || TRIM(p_meter_number) || ' already exists. Nothing was saved.');
    WHEN OTHERS THEN
        ROLLBACK TO sp_onboard;
        p_customer_id := NULL;
        p_meter_id    := NULL;
        RAISE;
END proc_onboard_customer;
/
SHOW ERRORS
