-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       plsql/triggers/05_simple_triggers.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Simple triggers: one statement-level BEFORE trigger on each protected table. They fire once per statement, before
-- any row is touched, so a denied statement does no work at all.
-- Protected tables: CUSTOMER, METER_READING (employees' daily data entry) and BILL (compound trigger, next script).
-- METER is not protected on purpose: the automatic tamper detection (proc_log_tamper_event) must be able to mark a
-- meter TAMPERED on any day, including weekdays. TAMPER_EVENT and the audit tables are never blocked either.
CREATE OR REPLACE TRIGGER trg_customer_rule
BEFORE INSERT OR UPDATE OR DELETE ON customer
BEGIN
    proc_enforce_rule('CUSTOMER',
        CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_customer_rule;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_meter_reading_rule
BEFORE INSERT OR UPDATE OR DELETE ON meter_reading
BEGIN
    proc_enforce_rule('METER_READING',
        CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_meter_reading_rule;
/
SHOW ERRORS
