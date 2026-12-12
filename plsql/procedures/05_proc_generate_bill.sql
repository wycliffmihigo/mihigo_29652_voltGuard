-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       procedures/05_proc_generate_bill.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Task:    create the bill for one meter reading: consumption = this reading minus the meter's previous reading,
--          priced with the tariff version valid on the issue date and the customer's category.
-- Parameters: IN meter_reading_id; IN OUT issue date (NULL in = today; the date really used comes back out);
--          OUT bill_id and total_amount.
-- Transaction: SAVEPOINT at the start; any failure rolls back to it. No COMMIT here, the caller commits.
-- Errors:  -20231 reading not found, -20232 first reading (nothing to bill) or meter without a customer,
--          -20233 reading already billed, plus -2010x/-2011x from the functions.
CREATE OR REPLACE PROCEDURE proc_generate_bill (
    p_meter_reading_id IN     meter_reading.meter_reading_id%TYPE,
    p_issue_date       IN OUT bill.issue_date%TYPE,
    p_bill_id          OUT    bill.bill_id%TYPE,
    p_total_amount     OUT    bill.total_amount%TYPE
) IS
    v_step         VARCHAR2(20);
    v_meter_id     meter_reading.meter_id%TYPE;
    v_kwh          meter_reading.kwh_value%TYPE;
    v_reading_date meter_reading.reading_date%TYPE;
    v_previous_kwh meter_reading.kwh_value%TYPE;
    v_consumption  bill.consumption_kwh%TYPE;
    v_category_id  customer.category_id%TYPE;
    v_version_id   tariff_version.tariff_version_id%TYPE;
BEGIN
    SAVEPOINT sp_generate_bill;

    IF p_issue_date IS NULL THEN
        p_issue_date := TRUNC(SYSDATE);
    END IF;

    v_step := 'READING';
    SELECT meter_id, kwh_value, reading_date
    INTO   v_meter_id, v_kwh, v_reading_date
    FROM   meter_reading
    WHERE  meter_reading_id = p_meter_reading_id;

    SELECT MAX(kwh_value) KEEP (DENSE_RANK LAST ORDER BY reading_date)
    INTO   v_previous_kwh
    FROM   meter_reading
    WHERE  meter_id = v_meter_id
    AND    reading_date < v_reading_date;

    IF v_previous_kwh IS NULL THEN
        RAISE_APPLICATION_ERROR(-20232, 'This is the first reading of the meter, so there is no consumption to bill.');
    END IF;
    v_consumption := ROUND(v_kwh - v_previous_kwh, 3);

    v_step := 'CUSTOMER';
    SELECT c.category_id
    INTO   v_category_id
    FROM   meter m
    JOIN   customer c ON c.customer_id = m.customer_id
    WHERE  m.meter_id = v_meter_id;

    v_version_id   := func_get_tariff_version(p_issue_date);
    p_total_amount := func_calc_bill_amount(v_consumption, v_version_id, v_category_id);

    INSERT INTO bill (meter_reading_id, tariff_version_id, consumption_kwh, total_amount, issue_date)
    VALUES (p_meter_reading_id, v_version_id, v_consumption, p_total_amount, p_issue_date)
    RETURNING bill_id INTO p_bill_id;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        ROLLBACK TO sp_generate_bill;
        p_bill_id := NULL;
        p_total_amount := NULL;
        IF v_step = 'READING' THEN
            RAISE_APPLICATION_ERROR(-20231, 'Meter reading ' || p_meter_reading_id || ' does not exist.');
        ELSE
            RAISE_APPLICATION_ERROR(-20232, 'The meter of this reading has no customer, so it cannot be billed.');
        END IF;
    WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK TO sp_generate_bill;
        p_bill_id := NULL;
        p_total_amount := NULL;
        RAISE_APPLICATION_ERROR(-20233, 'Meter reading ' || p_meter_reading_id || ' already has a bill.');
    WHEN OTHERS THEN
        ROLLBACK TO sp_generate_bill;
        p_bill_id := NULL;
        p_total_amount := NULL;
        RAISE;
END proc_generate_bill;
/
SHOW ERRORS
