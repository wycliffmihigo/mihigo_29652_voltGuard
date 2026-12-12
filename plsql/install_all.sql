-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       install_all.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Runs every Phase V object script in the right order. Open this file in SQL Developer and press F5 once.
SET ECHO ON
SET DEFINE OFF

-- >>>>>>>>>> functions/01_func_get_tariff_version.sql
-- Purpose: LOOKUP. Returns the tariff version that is valid on a given date.
-- Called by: proc_generate_bill and pkg_voltguard_billing.proc_bill_all_unbilled.
-- Errors:  -20101 date missing, -20102 no version valid on that date, -20103 more than one valid.
CREATE OR REPLACE FUNCTION func_get_tariff_version (
    p_date IN DATE
) RETURN tariff_version.tariff_version_id%TYPE IS
    v_version_id tariff_version.tariff_version_id%TYPE;
BEGIN
    IF p_date IS NULL THEN
        RAISE_APPLICATION_ERROR(-20101, 'A date is required to find the tariff version.');
    END IF;

    SELECT tariff_version_id
    INTO   v_version_id
    FROM   tariff_version
    WHERE  p_date >= effective_from
    AND    (effective_to IS NULL OR p_date <= effective_to);

    RETURN v_version_id;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20102, 'No tariff version is valid on ' || TO_CHAR(p_date, 'YYYY-MM-DD') || '.');
    WHEN TOO_MANY_ROWS THEN
        RAISE_APPLICATION_ERROR(-20103, 'More than one tariff version is valid on ' || TO_CHAR(p_date, 'YYYY-MM-DD') || '. Check the tariff dates.');
END func_get_tariff_version;
/
SHOW ERRORS

-- >>>>>>>>>> functions/02_func_calc_bill_amount.sql
-- Purpose: CALCULATION. Prices a consumption in kWh with the step-by-step bands of one tariff version and one
--          customer category. Each band charges only the kWh that fall inside it (0-20 at one rate, 20-50 at the next...).
-- Called by: proc_generate_bill and pkg_voltguard_billing.proc_bill_all_unbilled.
-- Errors:  -20111 consumption missing or negative, -20112 no bands for that version and category.
CREATE OR REPLACE FUNCTION func_calc_bill_amount (
    p_kwh               IN NUMBER,
    p_tariff_version_id IN tariff_band.tariff_version_id%TYPE,
    p_category_id       IN tariff_band.category_id%TYPE
) RETURN bill.total_amount%TYPE IS
    v_band_count PLS_INTEGER;
    v_total      NUMBER;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 THEN
        RAISE_APPLICATION_ERROR(-20111, 'Consumption must be zero or more kWh.');
    END IF;

    SELECT COUNT(*)
    INTO   v_band_count
    FROM   tariff_band
    WHERE  tariff_version_id = p_tariff_version_id
    AND    category_id       = p_category_id;

    IF v_band_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20112, 'No tariff bands exist for this tariff version and customer category.');
    END IF;

    -- kWh inside a band = the smaller of (consumption, band top) minus the band bottom, never below zero.
    -- A band with no top (band_max_kwh is NULL) is open-ended, so its top is the consumption itself.
    SELECT NVL(SUM(GREATEST(LEAST(p_kwh, NVL(band_max_kwh, p_kwh)) - band_min_kwh, 0) * rate_per_kwh), 0)
    INTO   v_total
    FROM   tariff_band
    WHERE  tariff_version_id = p_tariff_version_id
    AND    category_id       = p_category_id;

    RETURN ROUND(v_total, 2);
END func_calc_bill_amount;
/
SHOW ERRORS

-- >>>>>>>>>> functions/03_func_is_valid_reading.sql
-- Purpose: VALIDATION. A new cumulative reading is valid when it is not lower than the meter's latest earlier reading.
--          A lower value means the meter was turned back, which is the tamper rule of the system.
-- Returns: 'Y' valid, 'N' not valid (including a missing or negative value or a missing date).
-- Called by: can be used in queries and in proc_record_meter_reading checks.
CREATE OR REPLACE FUNCTION func_is_valid_reading (
    p_meter_id     IN meter_reading.meter_id%TYPE,
    p_kwh          IN meter_reading.kwh_value%TYPE,
    p_reading_date IN meter_reading.reading_date%TYPE
) RETURN VARCHAR2 IS
    v_last_kwh meter_reading.kwh_value%TYPE;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 OR p_reading_date IS NULL THEN
        RETURN 'N';
    END IF;

    -- value of the latest reading before the new date (NULL when the meter has no earlier reading)
    SELECT MAX(kwh_value) KEEP (DENSE_RANK LAST ORDER BY reading_date)
    INTO   v_last_kwh
    FROM   meter_reading
    WHERE  meter_id = p_meter_id
    AND    reading_date < p_reading_date;

    IF v_last_kwh IS NULL OR p_kwh >= v_last_kwh THEN
        RETURN 'Y';
    END IF;
    RETURN 'N';
END func_is_valid_reading;
/
SHOW ERRORS

-- >>>>>>>>>> functions/04_func_is_meter_active.sql
-- Purpose: VALIDATION / LOOKUP. Tells whether a meter exists and is ACTIVE (INACTIVE and TAMPERED meters are not).
-- Returns: 'Y' active, 'N' not active. Error -20131 when the meter does not exist.
CREATE OR REPLACE FUNCTION func_is_meter_active (
    p_meter_id IN meter.meter_id%TYPE
) RETURN VARCHAR2 IS
    v_status meter.status%TYPE;
BEGIN
    SELECT status
    INTO   v_status
    FROM   meter
    WHERE  meter_id = p_meter_id;

    IF v_status = 'ACTIVE' THEN
        RETURN 'Y';
    END IF;
    RETURN 'N';
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20131, 'Meter ' || p_meter_id || ' does not exist.');
END func_is_meter_active;
/
SHOW ERRORS

-- >>>>>>>>>> procedures/01_proc_register_customer.sql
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

-- >>>>>>>>>> procedures/02_proc_onboard_customer.sql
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

-- >>>>>>>>>> procedures/03_proc_log_tamper_event.sql
-- Task:    record a tamper attempt, mark the meter TAMPERED and write an audit line.
-- Parameters: IN meter, attempted value, previous value; OUT the new tamper_id.
-- AUTONOMOUS_TRANSACTION: this procedure commits on its own, on purpose. The reading that triggered it is rejected
-- and the caller's work is rolled back, but the evidence of the tamper attempt must survive that rollback.
-- Errors:  -20241 the event could not be logged.
CREATE OR REPLACE PROCEDURE proc_log_tamper_event (
    p_meter_id        IN  tamper_event.meter_id%TYPE,
    p_attempted_value IN  tamper_event.attempted_value%TYPE,
    p_previous_value  IN  tamper_event.previous_value%TYPE,
    p_tamper_id       OUT tamper_event.tamper_id%TYPE
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO tamper_event (meter_id, attempted_value, previous_value, event_time)
    VALUES (p_meter_id, p_attempted_value, p_previous_value, SYSDATE)
    RETURNING tamper_id INTO p_tamper_id;

    UPDATE meter
    SET    status = 'TAMPERED'
    WHERE  meter_id = p_meter_id;

    INSERT INTO audit_log (table_name, action, details)
    VALUES ('TAMPER_EVENT', 'INSERT',
            SUBSTR('Meter ' || p_meter_id || ': attempted ' || p_attempted_value || ' is lower than previous ' || p_previous_value, 1, 400));

    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        p_tamper_id := NULL;
        RAISE_APPLICATION_ERROR(-20241, 'The tamper event could not be logged: ' || SQLERRM);
END proc_log_tamper_event;
/
SHOW ERRORS

-- >>>>>>>>>> procedures/04_proc_record_meter_reading.sql
-- Task:    store a new cumulative reading for a meter. Rejects readings that go backwards (tamper rule).
-- Parameters: IN meter, kWh value, reading date; OUT the new meter_reading_id.
-- Rules:   the meter must exist and be ACTIVE; the value cannot be negative; a value lower than the previous reading
--          logs a tamper event (proc_log_tamper_event) and is rejected; an equal value is allowed (no consumption).
-- Commit:  none here, the caller commits.
-- Errors:  -20221 value missing or negative, -20222 date missing, -20223 meter not found, -20224 meter not ACTIVE,
--          -20225 tamper suspected (reading lower than the previous one), -20226 reading already exists for that time.
CREATE OR REPLACE PROCEDURE proc_record_meter_reading (
    p_meter_id       IN  meter.meter_id%TYPE,
    p_kwh            IN  meter_reading.kwh_value%TYPE,
    p_reading_date   IN  meter_reading.reading_date%TYPE,
    p_reading_id     OUT meter_reading.meter_reading_id%TYPE
) IS
    e_meter_not_active EXCEPTION;                         -- user-defined exception
    v_status    meter.status%TYPE;
    v_last_kwh  meter_reading.kwh_value%TYPE;
    v_tamper_id tamper_event.tamper_id%TYPE;
BEGIN
    IF p_kwh IS NULL OR p_kwh < 0 THEN
        RAISE_APPLICATION_ERROR(-20221, 'The reading must be zero or more kWh.');
    END IF;
    IF p_reading_date IS NULL THEN
        RAISE_APPLICATION_ERROR(-20222, 'The reading date is required.');
    END IF;

    SELECT status INTO v_status FROM meter WHERE meter_id = p_meter_id;

    IF v_status <> 'ACTIVE' THEN
        RAISE e_meter_not_active;
    END IF;

    SELECT MAX(kwh_value) KEEP (DENSE_RANK LAST ORDER BY reading_date)
    INTO   v_last_kwh
    FROM   meter_reading
    WHERE  meter_id = p_meter_id
    AND    reading_date < p_reading_date;

    IF v_last_kwh IS NOT NULL AND p_kwh < v_last_kwh THEN
        proc_log_tamper_event(p_meter_id, p_kwh, v_last_kwh, v_tamper_id);
        RAISE_APPLICATION_ERROR(-20225, 'Tamper suspected: the reading ' || p_kwh || ' is lower than the previous reading '
                                        || v_last_kwh || '. Tamper event ' || v_tamper_id || ' was logged.');
    END IF;

    INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
    VALUES (p_meter_id, p_reading_date, p_kwh)
    RETURNING meter_reading_id INTO p_reading_id;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20223, 'Meter ' || p_meter_id || ' does not exist.');
    WHEN e_meter_not_active THEN
        RAISE_APPLICATION_ERROR(-20224, 'Meter ' || p_meter_id || ' is ' || v_status || ', so it cannot receive readings.');
    WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(-20226, 'This meter already has a reading at that date and time.');
END proc_record_meter_reading;
/
SHOW ERRORS

-- >>>>>>>>>> procedures/05_proc_generate_bill.sql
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

-- >>>>>>>>>> packages/01_pkg_voltguard_billing_spec.sql
-- Package: billing tools that belong together. PUBLIC: the two items below and the constants.
-- PRIVATE (only in the body): proc_write_audit, so no outside program can write fake audit lines.
CREATE OR REPLACE PACKAGE pkg_voltguard_billing IS
    -- values that may change are kept here once, not typed inside the code
    c_status_unpaid CONSTANT bill.status%TYPE := 'UNPAID';
    c_batch_size    CONSTANT PLS_INTEGER      := 100;     -- rows fetched per BULK COLLECT round

    -- Bills every meter reading that has no bill yet. IN OUT issue date (NULL in = today).
    PROCEDURE proc_bill_all_unbilled (
        p_issue_date    IN OUT bill.issue_date%TYPE,
        p_bills_created OUT    PLS_INTEGER,
        p_bills_skipped OUT    PLS_INTEGER
    );

    -- Total of the unpaid and overdue bills of one customer.
    FUNCTION func_unpaid_total (
        p_customer_id IN customer.customer_id%TYPE
    ) RETURN NUMBER;
END pkg_voltguard_billing;
/
SHOW ERRORS

-- >>>>>>>>>> packages/02_pkg_voltguard_billing_body.sql
CREATE OR REPLACE PACKAGE BODY pkg_voltguard_billing IS

    -- PRIVATE: writes one audit line. Part of the caller's transaction, so it is undone if the caller rolls back.
    PROCEDURE proc_write_audit (
        p_action  IN audit_log.action%TYPE,
        p_details IN audit_log.details%TYPE
    ) IS
    BEGIN
        INSERT INTO audit_log (table_name, action, details)
        VALUES ('BILL', p_action, SUBSTR(p_details, 1, 400));
    END proc_write_audit;

    -- PUBLIC: bulk billing. One explicit cursor, BULK COLLECT in rounds of c_batch_size, one FORALL insert per round.
    -- Transaction: SAVEPOINT at the start; any unexpected error undoes the whole batch. No COMMIT, the caller commits.
    -- A reading that cannot be priced (for example a category with no bands) is skipped and counted, not fatal.
    -- Errors: -20301 the batch failed and was undone.
    PROCEDURE proc_bill_all_unbilled (
        p_issue_date    IN OUT bill.issue_date%TYPE,
        p_bills_created OUT    PLS_INTEGER,
        p_bills_skipped OUT    PLS_INTEGER
    ) IS
        CURSOR cur_unbilled IS
            SELECT r.meter_reading_id, r.consumption, c.category_id
            FROM  (SELECT meter_reading_id, meter_id,
                          kwh_value - LAG(kwh_value) OVER (PARTITION BY meter_id ORDER BY reading_date) AS consumption
                   FROM   meter_reading) r
            JOIN   meter    m ON m.meter_id    = r.meter_id
            JOIN   customer c ON c.customer_id = m.customer_id
            WHERE  r.consumption IS NOT NULL
            AND    NOT EXISTS (SELECT 1 FROM bill b WHERE b.meter_reading_id = r.meter_reading_id)
            ORDER BY r.meter_reading_id;

        TYPE t_unbilled_rows IS TABLE OF cur_unbilled%ROWTYPE;
        TYPE t_reading_ids   IS TABLE OF bill.meter_reading_id%TYPE INDEX BY PLS_INTEGER;
        TYPE t_consumptions  IS TABLE OF bill.consumption_kwh%TYPE  INDEX BY PLS_INTEGER;
        TYPE t_amounts       IS TABLE OF bill.total_amount%TYPE     INDEX BY PLS_INTEGER;

        v_rows       t_unbilled_rows;
        l_reading_id t_reading_ids;
        l_kwh        t_consumptions;
        l_amount     t_amounts;
        v_ready      PLS_INTEGER;
        v_version_id tariff_version.tariff_version_id%TYPE;
    BEGIN
        SAVEPOINT sp_bill_batch;

        IF p_issue_date IS NULL THEN
            p_issue_date := TRUNC(SYSDATE);
        END IF;
        p_bills_created := 0;
        p_bills_skipped := 0;
        v_version_id    := func_get_tariff_version(p_issue_date);

        OPEN cur_unbilled;
        LOOP
            FETCH cur_unbilled BULK COLLECT INTO v_rows LIMIT c_batch_size;
            EXIT WHEN v_rows.COUNT = 0;

            l_reading_id.DELETE;
            l_kwh.DELETE;
            l_amount.DELETE;
            v_ready := 0;

            FOR i IN 1 .. v_rows.COUNT LOOP
                BEGIN
                    l_amount(v_ready + 1)     := func_calc_bill_amount(v_rows(i).consumption, v_version_id, v_rows(i).category_id);
                    l_reading_id(v_ready + 1) := v_rows(i).meter_reading_id;
                    l_kwh(v_ready + 1)        := ROUND(v_rows(i).consumption, 3);
                    v_ready := v_ready + 1;
                EXCEPTION
                    WHEN OTHERS THEN
                        p_bills_skipped := p_bills_skipped + 1;
                END;
            END LOOP;

            FORALL j IN 1 .. v_ready
                INSERT INTO bill (meter_reading_id, tariff_version_id, consumption_kwh, total_amount, issue_date, status)
                VALUES (l_reading_id(j), v_version_id, l_kwh(j), l_amount(j), p_issue_date, c_status_unpaid);

            p_bills_created := p_bills_created + v_ready;
        END LOOP;
        CLOSE cur_unbilled;

        proc_write_audit('INSERT', 'Batch billing: ' || p_bills_created || ' bills created, ' || p_bills_skipped || ' skipped.');
    EXCEPTION
        WHEN OTHERS THEN
            IF cur_unbilled%ISOPEN THEN
                CLOSE cur_unbilled;
            END IF;
            ROLLBACK TO sp_bill_batch;
            p_bills_created := 0;
            RAISE_APPLICATION_ERROR(-20301, 'Batch billing failed and was undone: ' || SQLERRM);
    END proc_bill_all_unbilled;

    -- PUBLIC: unpaid total of one customer. Errors: -20302 customer not found.
    FUNCTION func_unpaid_total (
        p_customer_id IN customer.customer_id%TYPE
    ) RETURN NUMBER IS
        v_customers PLS_INTEGER;
        v_total     NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_customers FROM customer WHERE customer_id = p_customer_id;
        IF v_customers = 0 THEN
            RAISE_APPLICATION_ERROR(-20302, 'Customer ' || p_customer_id || ' does not exist.');
        END IF;

        SELECT NVL(SUM(b.total_amount), 0)
        INTO   v_total
        FROM   bill b
        JOIN   meter_reading r ON r.meter_reading_id = b.meter_reading_id
        JOIN   meter         m ON m.meter_id         = r.meter_id
        WHERE  m.customer_id = p_customer_id
        AND    b.status IN ('UNPAID', 'OVERDUE');

        RETURN v_total;
    END func_unpaid_total;

END pkg_voltguard_billing;
/
SHOW ERRORS

-- >>>>>>>>>> 00_compile_check.sql
-- Proof that every Phase V object compiled: all rows must say VALID and the error count must be 0.
SET ECHO ON
SET LINESIZE 200
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
ORDER  BY object_type, object_name;

SELECT COUNT(*) AS invalid_objects
FROM   user_objects
WHERE  object_type IN ('FUNCTION','PROCEDURE','PACKAGE','PACKAGE BODY')
AND    status <> 'VALID';

SELECT COUNT(*) AS compile_errors
FROM   user_errors;
