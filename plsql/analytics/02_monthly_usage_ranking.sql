/*
  Name: Wycliff Mihigo
  Student ID: 29652
  Group: Tue
  Project: VoltGuard Rwanda
*/
SELECT 
    meter_id, 
    cumulative_kwh,
    RANK() OVER (ORDER BY cumulative_kwh DESC) as usage_rank
FROM METER_READING
WHERE EXTRACT(MONTH FROM reading_date) = EXTRACT(MONTH FROM SYSDATE);
