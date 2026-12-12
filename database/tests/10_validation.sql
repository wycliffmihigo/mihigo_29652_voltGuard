-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      10_validation.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 10: validate the loaded data. Run each block with F9 (one grid each) or the whole file with F5.

-- V1. Row counts: staging against the tables. Any difference must be explained.
COLUMN what FORMAT A60
SELECT 'staging rows (stg_power)' AS what, COUNT(*) AS total FROM stg_power
UNION ALL SELECT 'POWER_READING rows (expected = staging rows)', COUNT(*) FROM power_reading
UNION ALL SELECT 'staging rows with a power value', COUNT(global_active_power) FROM stg_power
UNION ALL SELECT 'POWER_READING rows with a power value (expected = line above)', COUNT(active_power_kw) FROM power_reading
UNION ALL SELECT 'CIRCUIT_READING rows (expected = staging rows x 3 circuits)', COUNT(*) FROM circuit_reading
UNION ALL SELECT 'staging rows x 3', COUNT(*) * 3 FROM stg_power;
-- Explanation: the counts are equal. Nothing was lost. The 2 minutes with missing values were kept (with NULL),
-- and each staging row produces one POWER_READING row and three CIRCUIT_READING rows (one per sub-metered circuit).

-- V2. No orphans: child rows whose parent is missing (every line must be 0).
COLUMN foreign_key FORMAT A40
SELECT 'fk_customer_district' AS foreign_key, COUNT(*) AS orphans FROM customer c WHERE NOT EXISTS (SELECT 1 FROM district d WHERE d.district_id = c.district_id)
UNION ALL SELECT 'fk_customer_customer_category', COUNT(*) FROM customer c WHERE NOT EXISTS (SELECT 1 FROM customer_category x WHERE x.category_id = c.category_id)
UNION ALL SELECT 'fk_meter_customer (meters with a customer)', COUNT(*) FROM meter m WHERE m.customer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer c WHERE c.customer_id = m.customer_id)
UNION ALL SELECT 'fk_power_reading_meter', COUNT(*) FROM power_reading p WHERE NOT EXISTS (SELECT 1 FROM meter m WHERE m.meter_id = p.meter_id)
UNION ALL SELECT 'fk_circuit_reading_power_reading', COUNT(*) FROM circuit_reading cr WHERE NOT EXISTS (SELECT 1 FROM power_reading p WHERE p.power_reading_id = cr.power_reading_id)
UNION ALL SELECT 'fk_circuit_reading_circuit', COUNT(*) FROM circuit_reading cr WHERE NOT EXISTS (SELECT 1 FROM circuit c WHERE c.circuit_id = cr.circuit_id)
UNION ALL SELECT 'fk_meter_reading_meter', COUNT(*) FROM meter_reading r WHERE NOT EXISTS (SELECT 1 FROM meter m WHERE m.meter_id = r.meter_id)
UNION ALL SELECT 'fk_tariff_band_tariff_version', COUNT(*) FROM tariff_band t WHERE NOT EXISTS (SELECT 1 FROM tariff_version v WHERE v.tariff_version_id = t.tariff_version_id)
UNION ALL SELECT 'fk_tariff_band_customer_category', COUNT(*) FROM tariff_band t WHERE NOT EXISTS (SELECT 1 FROM customer_category x WHERE x.category_id = t.category_id)
UNION ALL SELECT 'fk_bill_meter_reading', COUNT(*) FROM bill b WHERE NOT EXISTS (SELECT 1 FROM meter_reading r WHERE r.meter_reading_id = b.meter_reading_id)
UNION ALL SELECT 'fk_bill_tariff_version', COUNT(*) FROM bill b WHERE NOT EXISTS (SELECT 1 FROM tariff_version v WHERE v.tariff_version_id = b.tariff_version_id)
UNION ALL SELECT 'fk_tamper_event_meter', COUNT(*) FROM tamper_event t WHERE NOT EXISTS (SELECT 1 FROM meter m WHERE m.meter_id = t.meter_id);

-- V3. All table constraints are still ENABLED and VALIDATED (view constraints O and V are left out on purpose).
SELECT constraint_type, status, validated, COUNT(*) AS total
FROM   user_constraints
WHERE  constraint_type IN ('C','P','R','U')
GROUP  BY constraint_type, status, validated
ORDER  BY constraint_type;

-- V4. Any constraint that is NOT enabled or NOT validated (expected: no rows).
SELECT constraint_name, table_name, status, validated
FROM   user_constraints
WHERE  constraint_type IN ('C','P','R','U') AND (status <> 'ENABLED' OR validated <> 'VALIDATED');

-- V5. Rows in every table (the 100-500+ rows requirement for the main tables).
SELECT 'POWER_READING' AS table_name, COUNT(*) AS row_count FROM power_reading
UNION ALL SELECT 'CIRCUIT_READING', COUNT(*) FROM circuit_reading
UNION ALL SELECT 'METER_READING', COUNT(*) FROM meter_reading
UNION ALL SELECT 'BILL', COUNT(*) FROM bill
UNION ALL SELECT 'CUSTOMER', COUNT(*) FROM customer
UNION ALL SELECT 'METER', COUNT(*) FROM meter
UNION ALL SELECT 'DISTRICT', COUNT(*) FROM district;
