-- How busy is the lab each month, by sample type?
SELECT strftime('%Y-%m', s.received_date) AS month,
       COUNT(DISTINCT s.sample_id)        AS samples,
       COUNT(*)                           AS tests,
       SUM(CASE WHEN s.matrix = 'water' THEN 1 ELSE 0 END) AS water_tests,
       SUM(CASE WHEN s.matrix = 'soil'  THEN 1 ELSE 0 END) AS soil_tests,
       SUM(CASE WHEN s.matrix = 'food'  THEN 1 ELSE 0 END) AS food_tests
FROM samples s
JOIN sample_tests st ON st.sample_id = s.sample_id
GROUP BY month
ORDER BY month;
