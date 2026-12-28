-- Which samples were too old on arrival for the test ordered?
-- These are loaded, because the lab and the client decide what to do next.
SELECT c.client_name,
       o.order_ref,
       s.sample_ref,
       t.test_name,
       CAST(julianday(s.received_date) - julianday(s.collected_date) AS INTEGER) AS days_old,
       t.max_hold_days AS days_allowed
FROM sample_tests st
JOIN samples s ON s.sample_id   = st.sample_id
JOIN orders o  ON o.order_id    = s.order_id
JOIN clients c ON c.client_code = o.client_code
JOIN tests t   ON t.test_code   = st.test_code
WHERE julianday(s.received_date) - julianday(s.collected_date) > t.max_hold_days
ORDER BY days_old - days_allowed DESC, c.client_name, o.order_ref, s.sample_ref;
