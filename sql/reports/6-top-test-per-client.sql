-- What does each client order most? Ties are all shown.
WITH counts AS (
    SELECT o.client_code, st.test_code, COUNT(*) AS times_ordered
    FROM orders o
    JOIN samples s       ON s.order_id   = o.order_id
    JOIN sample_tests st ON st.sample_id = s.sample_id
    GROUP BY o.client_code, st.test_code
),
ranked AS (
    SELECT *,
           RANK() OVER (
               PARTITION BY client_code
               ORDER BY times_ordered DESC
           ) AS place
    FROM counts
)
SELECT c.client_name, t.test_name, r.times_ordered
FROM ranked r
JOIN clients c ON c.client_code = r.client_code
JOIN tests t   ON t.test_code   = r.test_code
WHERE r.place = 1
ORDER BY c.client_name, t.test_name;
