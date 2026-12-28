-- How many results are due each week? Weeks start on Monday.
WITH due AS (
    SELECT date(st.due_date, 'weekday 0', '-6 days') AS week_starting,
           s.matrix
    FROM sample_tests st
    JOIN samples s ON s.sample_id = st.sample_id
)
SELECT week_starting,
       COUNT(*) AS tests_due,
       SUM(CASE WHEN matrix = 'water' THEN 1 ELSE 0 END) AS water,
       SUM(CASE WHEN matrix = 'soil'  THEN 1 ELSE 0 END) AS soil,
       SUM(CASE WHEN matrix = 'food'  THEN 1 ELSE 0 END) AS food
FROM due
GROUP BY week_starting
ORDER BY week_starting;
