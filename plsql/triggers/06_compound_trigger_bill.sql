-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/06_compound_trigger_bill.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Compound trigger on BILL. One trigger, four timing points, shared variables:
--   BEFORE STATEMENT: check the rule once; a denied statement stops here and is logged as DENIED.
--   AFTER EACH ROW:   count the rows the statement really changed.
--   AFTER STATEMENT:  write ONE audit line with the row count (ALLOWED).
-- Why compound: bulk billing (pkg_voltguard_billing) inserts hundreds of bills in one statement. A simple row-level
-- trigger would write one audit line per bill (and could not read the BILL table without a mutating-table error).
-- A simple statement-level trigger writes one line but cannot know how many rows were changed. The compound trigger
-- gives one line per statement WITH the count, because the count is kept in a variable shared by its timing points.
CREATE OR REPLACE TRIGGER trg_bill_rule
FOR INSERT OR UPDATE OR DELETE ON bill
COMPOUND TRIGGER

    v_rows      PLS_INTEGER := 0;
    v_operation VARCHAR2(10);

    BEFORE STATEMENT IS
    BEGIN
        v_rows := 0;
        v_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
        proc_enforce_rule('BILL', v_operation, 'N');
    END BEFORE STATEMENT;

    AFTER EACH ROW IS
    BEGIN
        v_rows := v_rows + 1;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        proc_log_rule_attempt('BILL', v_operation, 'ALLOWED', 'WEEKEND', v_rows, func_effective_date);
    END AFTER STATEMENT;

END trg_bill_rule;
/
SHOW ERRORS
