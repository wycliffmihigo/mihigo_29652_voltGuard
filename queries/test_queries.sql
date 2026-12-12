-- ============================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:      test_queries.sql
-- Run as:      mihigo_admin, connected to the PDB tue_29652_mihigo_voltguard_db
-- ============================================================

SET ECHO ON
SET LINESIZE 200
-- Who, where and when (shown on every screenshot).
SELECT SYS_CONTEXT('USERENV','SESSION_USER') AS db_user,
       SYS_CONTEXT('USERENV','CON_NAME')     AS pdb,
       TO_CHAR(SYSDATE,'YYYY-MM-DD HH24:MI:SS') AS run_time
FROM   dual;

-- Task 10: test queries (joins, GROUP BY, subqueries and views). Run each block with F9.

-- Q1. JOIN (4 tables): customers with their district and meter.
SELECT c.customer_name, d.district_name, m.meter_number, m.status
FROM   customer c
JOIN   district d ON d.district_id = c.district_id
JOIN   meter m    ON m.customer_id = c.customer_id
ORDER  BY c.customer_name
FETCH FIRST 10 ROWS ONLY;

-- Q2. JOIN + GROUP BY: number of bills and total billed amount per district.
SELECT d.district_name, COUNT(*) AS bills, ROUND(SUM(b.total_amount), 2) AS total_rwf
FROM   bill b
JOIN   meter_reading mr ON mr.meter_reading_id = b.meter_reading_id
JOIN   meter m          ON m.meter_id = mr.meter_id
JOIN   customer c       ON c.customer_id = m.customer_id
JOIN   district d       ON d.district_id = c.district_id
GROUP  BY d.district_name
ORDER  BY bills DESC, d.district_name;

-- Q3. GROUP BY + HAVING: hours of the real day with the highest energy use (minute readings of meter VG-0001).
SELECT TO_CHAR(reading_ts, 'YYYY-MM-DD HH24') AS hour_of_day, ROUND(SUM(active_power_kw) / 60, 3) AS kwh
FROM   power_reading
GROUP  BY TO_CHAR(reading_ts, 'YYYY-MM-DD HH24')
HAVING SUM(active_power_kw) / 60 > 0
ORDER  BY kwh DESC;

-- Q4. SUBQUERY: minutes where the power was above the average power.
SELECT COUNT(*) AS minutes_above_average
FROM   power_reading
WHERE  active_power_kw > (SELECT AVG(active_power_kw) FROM power_reading);

-- Q5. SUBQUERY (IN, nested): meters that have a bill larger than the average bill.
SELECT meter_number
FROM   meter
WHERE  meter_id IN (SELECT mr.meter_id
                    FROM   bill b
                    JOIN   meter_reading mr ON mr.meter_reading_id = b.meter_reading_id
                    WHERE  b.total_amount > (SELECT AVG(total_amount) FROM bill))
ORDER  BY meter_number;

-- Q6. The two minutes with missing values (kept as NULL, not invented).
SELECT reading_ts, active_power_kw, voltage_v FROM power_reading WHERE active_power_kw IS NULL;

-- Q7 to Q11. The five views.
SELECT * FROM vw_meter_billing FETCH FIRST 10 ROWS ONLY;
SELECT * FROM vw_daily_consumption;
SELECT * FROM vw_circuit_energy_daily ORDER BY circuit_name;
SELECT * FROM vw_customer_directory FETCH FIRST 10 ROWS ONLY;
SELECT * FROM vw_active_meters FETCH FIRST 10 ROWS ONLY;
