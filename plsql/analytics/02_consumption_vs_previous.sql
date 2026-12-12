-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       analytics/02_consumption_vs_previous.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- BUSINESS QUESTION: did a meter use more or less than in its previous billing period, and by how much?
-- FUNCTION: LAG() brings the previous bill's consumption of the same meter onto the current row.
-- DECISION: a sudden jump (large positive pct_change) is checked for leaks or illegal connections; a sudden drop
--           is checked for a tampered or faulty meter.
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       m.meter_number,
       r.reading_date,
       b.consumption_kwh,
       LAG(b.consumption_kwh) OVER (PARTITION BY m.meter_id ORDER BY r.reading_date) AS previous_kwh,
       ROUND(100 * (b.consumption_kwh - LAG(b.consumption_kwh) OVER (PARTITION BY m.meter_id ORDER BY r.reading_date))
             / NULLIF(LAG(b.consumption_kwh) OVER (PARTITION BY m.meter_id ORDER BY r.reading_date), 0), 1) AS pct_change
FROM   bill b
JOIN   meter_reading r ON r.meter_reading_id = b.meter_reading_id
JOIN   meter         m ON m.meter_id         = r.meter_id
ORDER  BY m.meter_number, r.reading_date;
