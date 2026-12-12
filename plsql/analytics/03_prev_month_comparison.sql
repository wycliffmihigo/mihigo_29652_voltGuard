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
    LAG(cumulative_kwh) OVER (PARTITION BY meter_id ORDER BY reading_date) AS prev_reading_kwh,
    cumulative_kwh - LAG(cumulative_kwh) OVER (PARTITION BY meter_id ORDER BY reading_date) AS monthly_usage
FROM METER_READING;
