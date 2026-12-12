-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       analytics/03_running_total_billed.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- BUSINESS QUESTION: how much has each meter been billed in total so far, bill after bill?
-- FUNCTION: SUM() OVER (PARTITION BY meter ORDER BY date ROWS UNBOUNDED PRECEDING) is a running total.
-- DECISION: customers whose running total grows fastest are the first to receive payment reminders and
--           the first to be offered a payment plan.
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       m.meter_number,
       r.reading_date,
       b.total_amount,
       SUM(b.total_amount) OVER (PARTITION BY m.meter_id ORDER BY r.reading_date
                                 ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total_billed
FROM   bill b
JOIN   meter_reading r ON r.meter_reading_id = b.meter_reading_id
JOIN   meter         m ON m.meter_id         = r.meter_id
ORDER  BY m.meter_number, r.reading_date;
