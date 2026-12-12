-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      04_views.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 6: views. Each one has a purpose line. They can be created now; they return rows after the data load.

-- 1. REPORTING view: one readable line per bill, joining five tables.
--    LEFT JOIN keeps bills of meters whose customer was removed (meter.customer_id is NULL).
CREATE OR REPLACE VIEW vw_meter_billing AS
SELECT b.bill_id, b.issue_date, m.meter_number, c.customer_name, d.district_name,
       cc.category_name, b.consumption_kwh, b.total_amount, b.status
FROM   bill b
JOIN   meter_reading mr ON mr.meter_reading_id = b.meter_reading_id
JOIN   meter m          ON m.meter_id = mr.meter_id
LEFT JOIN customer c           ON c.customer_id = m.customer_id
LEFT JOIN district d           ON d.district_id = c.district_id
LEFT JOIN customer_category cc ON cc.category_id = c.category_id;

-- 2. SUMMARY view (GROUP BY): energy, peak power and average voltage per meter per day.
--    kWh = sum of the kW values / 60, because each value is the average for one minute.
CREATE OR REPLACE VIEW vw_daily_consumption AS
SELECT meter_id,
       TRUNC(reading_ts)                   AS reading_day,
       COUNT(*)                            AS minutes_recorded,
       COUNT(active_power_kw)              AS minutes_with_data,
       ROUND(SUM(active_power_kw) / 60, 3) AS energy_kwh,
       MAX(active_power_kw)                AS peak_kw,
       ROUND(AVG(voltage_v), 2)            AS avg_voltage_v
FROM   power_reading
GROUP  BY meter_id, TRUNC(reading_ts);

-- 3. SUMMARY view (GROUP BY): energy per circuit per day, with the circuit name.
CREATE OR REPLACE VIEW vw_circuit_energy_daily AS
SELECT TRUNC(pr.reading_ts) AS reading_day,
       c.circuit_name,
       COUNT(cr.energy_wh)  AS minutes_with_data,
       SUM(cr.energy_wh)    AS total_wh
FROM   circuit_reading cr
JOIN   power_reading pr ON pr.power_reading_id = cr.power_reading_id
JOIN   circuit c        ON c.circuit_id = cr.circuit_id
GROUP  BY TRUNC(pr.reading_ts), c.circuit_name;

-- 4. PROTECTED view WITH READ ONLY: a customer list for staff who may look but never change anything.
--    READ ONLY is used because the view joins tables and only exists for reading.
CREATE OR REPLACE VIEW vw_customer_directory AS
SELECT c.customer_id, c.customer_name, d.district_name, cc.category_name,
       (SELECT COUNT(*) FROM meter m WHERE m.customer_id = c.customer_id) AS meters
FROM   customer c
JOIN   district d           ON d.district_id = c.district_id
JOIN   customer_category cc ON cc.category_id = c.category_id
WITH READ ONLY;

-- 5. PROTECTED view WITH CHECK OPTION: only active meters. A row inserted or updated through this view
--    must still be an ACTIVE meter, otherwise Oracle rejects it. It is used to keep field staff
--    from deactivating a meter through this screen.
CREATE OR REPLACE VIEW vw_active_meters AS
SELECT meter_id, meter_number, customer_id, installed_date, status
FROM   meter
WHERE  status = 'ACTIVE'
WITH CHECK OPTION CONSTRAINT ck_vw_active_meters_status;

-- Check: the five views exist and compile (all must be VALID).
SELECT object_name, status FROM user_objects WHERE object_type = 'VIEW' ORDER BY object_name;
