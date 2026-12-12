-- ============================================================================
-- Name:        Mihigo Wycliff
-- Student ID:  29652
-- Group:       Tuesday
-- Project:     VoltGuard Rwanda: Electricity Billing and Meter Tamper Monitor
-- Script:       analytics/01_district_revenue_rank.sql
-- Run as:      MIHIGO_ADMIN in tue_29652_mihigo_voltguard_db
-- ============================================================================
-- BUSINESS QUESTION: which districts bring in the most billed money, and what share of the total does each one hold?
-- FUNCTIONS: RANK() orders the districts by total billed; RATIO_TO_REPORT() gives each district's share of the whole.
-- DECISION: the top-ranked districts need the most collection staff; a district with a very low share may have
--           unbilled or unregistered customers.
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS pdb,
       d.district_name,
       SUM(b.total_amount)                                          AS total_billed,
       RANK() OVER (ORDER BY SUM(b.total_amount) DESC)              AS revenue_rank,
       ROUND(100 * RATIO_TO_REPORT(SUM(b.total_amount)) OVER (), 1) AS share_pct
FROM   bill b
JOIN   meter_reading r ON r.meter_reading_id = b.meter_reading_id
JOIN   meter         m ON m.meter_id         = r.meter_id
JOIN   customer      c ON c.customer_id      = m.customer_id
JOIN   district      d ON d.district_id      = c.district_id
GROUP  BY d.district_name
ORDER  BY revenue_rank;
