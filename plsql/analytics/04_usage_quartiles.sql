-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       analytics/04_usage_quartiles.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- BUSINESS QUESTION: which meters belong to the heaviest 25 percent of users, and which to the lightest 25 percent?
-- FUNCTION: NTILE(4) splits the meters into four equal groups by total kWh (group 1 = highest users).
-- DECISION: group 1 is inspected first for illegal loads and offered a different tariff; group 4 (very low use)
--           is checked for faulty or bypassed meters.
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       meter_number,
       total_kwh,
       NTILE(4) OVER (ORDER BY total_kwh DESC) AS usage_quartile
FROM  (SELECT m.meter_number, SUM(b.consumption_kwh) AS total_kwh
       FROM   bill b
       JOIN   meter_reading r ON r.meter_reading_id = b.meter_reading_id
       JOIN   meter         m ON m.meter_id         = r.meter_id
       GROUP  BY m.meter_number)
ORDER  BY usage_quartile, total_kwh DESC;
