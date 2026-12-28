-- Which known clients need help with their files?
WITH bad AS (
    SELECT client_code,
           COUNT(DISTINCT file_id || '-' || line_no) AS rejected_rows
    FROM import_errors
    GROUP BY client_code
),
good AS (
    SELECT o.client_code, COUNT(*) AS accepted_rows
    FROM orders o
    JOIN samples s       ON s.order_id   = o.order_id
    JOIN sample_tests st ON st.sample_id = s.sample_id
    GROUP BY o.client_code
)
SELECT c.client_name,
       COALESCE(g.accepted_rows, 0) AS accepted,
       b.rejected_rows              AS rejected,
       ROUND(100.0 * b.rejected_rows
             / (b.rejected_rows + COALESCE(g.accepted_rows, 0)), 1) AS rejected_pct
FROM clients c
JOIN bad b       ON b.client_code = c.client_code
LEFT JOIN good g ON g.client_code = c.client_code
ORDER BY rejected_pct DESC, c.client_name;
