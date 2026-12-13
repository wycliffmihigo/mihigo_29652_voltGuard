-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       trace/04_trace_cleanup.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- Removes the trace test data and puts the rule back on the real date. RUN THIS when the tracing is finished.
SET ECHO ON
DELETE FROM meter_reading WHERE meter_id = (SELECT meter_id FROM meter WHERE meter_number = 'TRC-0001');
DELETE FROM meter         WHERE meter_number = 'TRC-0001';
DELETE FROM customer      WHERE customer_name = 'TEST trace customer';
COMMIT;
UPDATE rule_settings SET setting_value = NULL WHERE setting_name = 'TEST_DATE';
COMMIT;
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, setting_name, NVL(setting_value, '(empty: real date)') AS setting_value FROM rule_settings;
