-- Copies the valid rows into the final tables: order, then sample, then test.

INSERT INTO orders (client_code, order_ref, file_id)
SELECT DISTINCT v.client_code, v.order_ref, v.file_id
FROM valid_orders v
WHERE NOT EXISTS (
    SELECT 1
    FROM orders o
    WHERE o.client_code = v.client_code
      AND o.order_ref   = v.order_ref
);

INSERT INTO samples (order_id, sample_ref, matrix, collected_date, received_date)
SELECT DISTINCT o.order_id, v.sample_ref, v.matrix, v.collected_date, v.received_date
FROM valid_orders v
JOIN orders o
  ON  o.client_code = v.client_code
  AND o.order_ref   = v.order_ref
WHERE NOT EXISTS (
    SELECT 1
    FROM samples s
    WHERE s.order_id   = o.order_id
      AND s.sample_ref = v.sample_ref
);

INSERT INTO sample_tests (sample_id, test_code, due_date)
SELECT s.sample_id, v.test_code,
       date(v.received_date, '+' || t.turnaround_days || ' days')
FROM valid_orders v
JOIN orders o
  ON  o.client_code = v.client_code
  AND o.order_ref   = v.order_ref
JOIN samples s
  ON  s.order_id   = o.order_id
  AND s.sample_ref = v.sample_ref
JOIN tests t ON t.test_code = v.test_code;
