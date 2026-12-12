/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
SELECT 
    meter_id, 
    reading_date, 
    cumulative_kwh,
    SUM(cumulative_kwh) OVER (PARTITION BY meter_id ORDER BY reading_date) AS running_total_kwh
FROM METER_READING
ORDER BY meter_id, reading_date;
