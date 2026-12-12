-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       packages/02_pkg_voltguard_billing_body.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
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
