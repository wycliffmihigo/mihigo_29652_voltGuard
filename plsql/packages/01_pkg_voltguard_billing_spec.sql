-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       packages/01_pkg_voltguard_billing_spec.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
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
