-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      07_load_tables.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 9: load the tables from staging. Parent tables first, then child tables, so every foreign key
-- finds its parent. Data sources:  REAL = the UCI file (via stg_power) or an official document;
-- SIMULATED = generated here and labelled as such.

-- ---------- 1. Parent tables with no parent ----------
-- DISTRICT: the 30 districts of Rwanda (real names).
BEGIN
  FOR r IN (SELECT COLUMN_VALUE AS district_name FROM TABLE(SYS.ODCIVARCHAR2LIST(
      'Gasabo','Kicukiro','Nyarugenge',
      'Nyanza','Gisagara','Nyaruguru','Huye','Nyamagabe','Ruhango','Muhanga','Kamonyi',
      'Karongi','Rutsiro','Rubavu','Nyabihu','Ngororero','Rusizi','Nyamasheke',
      'Rulindo','Gakenke','Musanze','Burera','Gicumbi',
      'Rwamagana','Nyagatare','Gatsibo','Kayonza','Kirehe','Ngoma','Bugesera'))) LOOP
    INSERT INTO district (district_name) VALUES (r.district_name);
  END LOOP;
END;
/

-- CUSTOMER_CATEGORY: only the category whose tariff figures were taken from the RURA documents.
INSERT INTO customer_category (category_name) VALUES ('Residential');

-- CIRCUIT: the three sub-metered circuits named in the UCI dataset description (real).
INSERT INTO circuit (circuit_id, circuit_name, appliances) VALUES (1, 'Kitchen', 'Dishwasher, oven, microwave');
INSERT INTO circuit (circuit_id, circuit_name, appliances) VALUES (2, 'Laundry', 'Washing machine, tumble dryer, refrigerator, light');
INSERT INTO circuit (circuit_id, circuit_name, appliances) VALUES (3, 'Water heater and air conditioner', 'Electric water heater, air conditioner');

-- TARIFF_VERSION and TARIFF_BAND: residential prices from the RURA documents (real), VAT excluded.
INSERT INTO tariff_version (effective_from, effective_to, source_document)
VALUES (DATE '2020-01-21', DATE '2025-09-30', 'RURA decision of 21 January 2020');
INSERT INTO tariff_version (effective_from, effective_to, source_document)
VALUES (DATE '2025-10-01', NULL, 'RURA notice effective 1 October 2025');

INSERT INTO tariff_band (tariff_version_id, category_id, band_min_kwh, band_max_kwh, rate_per_kwh)
SELECT v.tariff_version_id, c.category_id, b.lo, b.hi, b.rate
FROM   tariff_version v, customer_category c,
       (SELECT 0 lo, 20 hi, 89 rate FROM dual UNION ALL
        SELECT 20, 50, 310 FROM dual UNION ALL
        SELECT 50, NULL, 369 FROM dual) b
WHERE  v.effective_from = DATE '2025-10-01' AND c.category_name = 'Residential';

INSERT INTO tariff_band (tariff_version_id, category_id, band_min_kwh, band_max_kwh, rate_per_kwh)
SELECT v.tariff_version_id, c.category_id, b.lo, b.hi, b.rate
FROM   tariff_version v, customer_category c,
       (SELECT 0 lo, 15 hi, 89 rate FROM dual UNION ALL
        SELECT 15, 50, 212 FROM dual) b
WHERE  v.effective_from = DATE '2020-01-21' AND c.category_name = 'Residential';
COMMIT;

-- ---------- 2. CUSTOMER and METER (SIMULATED: 20 customers, one meter each) ----------
INSERT INTO customer (customer_name, district_id, category_id)
SELECT 'Simulated customer ' || LPAD(g.lvl, 2, '0'), d.district_id, c.category_id
FROM   (SELECT LEVEL AS lvl FROM dual CONNECT BY LEVEL <= 20) g
JOIN   (SELECT district_id, ROW_NUMBER() OVER (ORDER BY district_id) AS rn FROM district) d
       ON d.rn = MOD(g.lvl * 7, 30) + 1
CROSS JOIN customer_category c
WHERE  c.category_name = 'Residential';

-- VG-0001 is the meter that receives the real UCI readings.
INSERT INTO meter (meter_number, customer_id, installed_date)
SELECT 'VG-' || LPAD(ROW_NUMBER() OVER (ORDER BY customer_id), 4, '0'),
       customer_id, DATE '2020-01-01' + MOD(customer_id * 37, 300)
FROM   customer;
COMMIT;

-- ---------- 3. POWER_READING (REAL, from staging). Text becomes date and numbers here. ----------
-- The number format is written out so the result does not depend on the computer's language settings.
INSERT INTO power_reading (meter_id, reading_ts, active_power_kw, reactive_power_kvar, voltage_v, intensity_a)
SELECT (SELECT meter_id FROM meter WHERE meter_number = 'VG-0001'),
       TO_DATE(s.reading_date || ' ' || s.reading_time, 'DD/MM/YYYY HH24:MI:SS'),
       TO_NUMBER(s.global_active_power,   '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,'''),
       TO_NUMBER(s.global_reactive_power, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,'''),
       TO_NUMBER(s.voltage,               '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,'''),
       TO_NUMBER(s.global_intensity,      '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''')
FROM   stg_power s
ORDER  BY TO_DATE(s.reading_date || ' ' || s.reading_time, 'DD/MM/YYYY HH24:MI:SS');

-- CIRCUIT_READING (REAL): the three Sub_metering columns become three rows per reading.
INSERT INTO circuit_reading (power_reading_id, circuit_id, energy_wh)
SELECT pr.power_reading_id, c.circuit_id,
       CASE c.circuit_id
         WHEN 1 THEN TO_NUMBER(s.sub_metering_1, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''')
         WHEN 2 THEN TO_NUMBER(s.sub_metering_2, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''')
         WHEN 3 THEN TO_NUMBER(s.sub_metering_3, '99999D999', 'NLS_NUMERIC_CHARACTERS=''.,''')
       END
FROM   stg_power s
JOIN   power_reading pr
       ON pr.meter_id = (SELECT meter_id FROM meter WHERE meter_number = 'VG-0001')
      AND pr.reading_ts = TO_DATE(s.reading_date || ' ' || s.reading_time, 'DD/MM/YYYY HH24:MI:SS')
CROSS JOIN circuit c;
COMMIT;

-- ---------- 4. METER_READING ----------
-- REAL (derived): for meter VG-0001, the cumulative kWh at the last recorded minute of each hour.
-- kWh = sum of the kW values / 60, because each value is the average for one minute.
INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
SELECT m.meter_id, h.read_at, ROUND(SUM(h.kwh) OVER (ORDER BY h.read_at), 3)
FROM  (SELECT MAX(reading_ts) AS read_at, SUM(active_power_kw) / 60 AS kwh
       FROM   power_reading
       WHERE  meter_id = (SELECT meter_id FROM meter WHERE meter_number = 'VG-0001')
       GROUP  BY TRUNC(reading_ts, 'HH24')) h
CROSS JOIN (SELECT meter_id FROM meter WHERE meter_number = 'VG-0001') m;

-- SIMULATED: 12 hourly cumulative readings for each of the other 19 meters.
INSERT INTO meter_reading (meter_id, reading_date, kwh_value)
SELECT m.meter_id,
       DATE '2006-12-21' + (g.lvl + 7) / 24,
       ROUND(g.lvl * (0.4 + MOD(m.meter_id, 5) * 0.15), 3)
FROM   meter m
CROSS JOIN (SELECT LEVEL AS lvl FROM dual CONNECT BY LEVEL <= 12) g
WHERE  m.meter_number <> 'VG-0001';
COMMIT;

-- ---------- 5. BILL (generated by the system) ----------
-- One bill for each reading except the first of a meter: consumption = this reading minus the previous one.
-- Price: the current (2025) residential bands, applied step by step.
INSERT INTO bill (meter_reading_id, tariff_version_id, consumption_kwh, total_amount, issue_date)
SELECT r.meter_reading_id, v.tariff_version_id, ROUND(r.consumption, 3),
       ROUND(LEAST(r.consumption, 20) * 89
           + GREATEST(LEAST(r.consumption, 50) - 20, 0) * 310
           + GREATEST(r.consumption - 50, 0) * 369, 2),
       TRUNC(SYSDATE)
FROM  (SELECT meter_reading_id,
              kwh_value - LAG(kwh_value) OVER (PARTITION BY meter_id ORDER BY reading_date) AS consumption
       FROM   meter_reading) r
CROSS JOIN (SELECT tariff_version_id FROM tariff_version WHERE effective_to IS NULL) v
WHERE  r.consumption IS NOT NULL;
COMMIT;

-- ---------- Check: rows in every table ----------
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb, t.table_name, t.row_count
FROM  (SELECT 'DISTRICT' AS table_name, COUNT(*) AS row_count FROM district UNION ALL
       SELECT 'CUSTOMER_CATEGORY', COUNT(*) FROM customer_category UNION ALL
       SELECT 'CIRCUIT', COUNT(*) FROM circuit UNION ALL
       SELECT 'TARIFF_VERSION', COUNT(*) FROM tariff_version UNION ALL
       SELECT 'TARIFF_BAND', COUNT(*) FROM tariff_band UNION ALL
       SELECT 'CUSTOMER', COUNT(*) FROM customer UNION ALL
       SELECT 'METER', COUNT(*) FROM meter UNION ALL
       SELECT 'POWER_READING', COUNT(*) FROM power_reading UNION ALL
       SELECT 'CIRCUIT_READING', COUNT(*) FROM circuit_reading UNION ALL
       SELECT 'METER_READING', COUNT(*) FROM meter_reading UNION ALL
       SELECT 'BILL', COUNT(*) FROM bill UNION ALL
       SELECT 'TAMPER_EVENT', COUNT(*) FROM tamper_event UNION ALL
       SELECT 'AUDIT_LOG', COUNT(*) FROM audit_log) t
ORDER BY t.table_name;
