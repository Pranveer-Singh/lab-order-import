-- Each rule adds one line to import_errors for every row that breaks it.
-- A row can break several rules, so the sender can fix everything at once.

-- 1. Required values
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT file_id, line_no, client_code, 'missing_value',
       'Empty:'
       || CASE WHEN order_ref      = '' THEN ' order_ref'      ELSE '' END
       || CASE WHEN client_code    = '' THEN ' client_code'    ELSE '' END
       || CASE WHEN sample_ref     = '' THEN ' sample_ref'     ELSE '' END
       || CASE WHEN matrix         = '' THEN ' matrix'         ELSE '' END
       || CASE WHEN collected_date = '' THEN ' collected_date' ELSE '' END
       || CASE WHEN received_date  = '' THEN ' received_date'  ELSE '' END
       || CASE WHEN test_code      = '' THEN ' test_code'      ELSE '' END
FROM clean_orders
WHERE '' IN (order_ref, client_code, sample_ref, matrix,
             collected_date, received_date, test_code);

-- 2. The client must exist
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT o.file_id, o.line_no, o.client_code, 'unknown_client',
       'No client with code ' || o.client_code
FROM clean_orders o
LEFT JOIN clients c ON c.client_code = o.client_code
WHERE o.client_code <> ''
  AND c.client_code IS NULL;

-- 3. The test must exist
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT o.file_id, o.line_no, o.client_code, 'unknown_test',
       'No test with code ' || o.test_code
FROM clean_orders o
LEFT JOIN tests t ON t.test_code = o.test_code
WHERE o.test_code <> ''
  AND t.test_code IS NULL;

-- 4. The test must suit the sample type
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT o.file_id, o.line_no, o.client_code, 'wrong_matrix',
       o.test_code || ' is for ' || t.matrix || ', not ' || o.matrix
FROM clean_orders o
JOIN tests t ON t.test_code = o.test_code
WHERE o.matrix <> ''
  AND o.matrix <> t.matrix;

-- 5. Dates must be real and written YYYY-MM-DD.
--    date() returns NULL or a different value when they are not.
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT file_id, line_no, client_code, 'bad_date',
       'Collected "' || collected_date || '", received "' || received_date || '"'
FROM clean_orders
WHERE (collected_date <> '' AND date(collected_date) IS NOT collected_date)
   OR (received_date  <> '' AND date(received_date)  IS NOT received_date);

-- 6. A sample cannot arrive before it was collected
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT file_id, line_no, client_code, 'received_before_collected',
       'Collected ' || collected_date || ', received ' || received_date
FROM clean_orders
WHERE date(collected_date) = collected_date
  AND date(received_date)  = received_date
  AND received_date < collected_date;

-- 7. A sample cannot have arrived in the future
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
SELECT file_id, line_no, client_code, 'received_in_future',
       'Received ' || received_date
FROM clean_orders
WHERE date(received_date) = received_date
  AND received_date > date('now', 'localtime');

-- The last two rules compare rows with each other, so they only look at rows
-- that passed everything above. A bad row must not knock out a good one.

-- 8. Rows for one sample must agree on its type and dates.
--    The sample already loaded, or else its first good row, is the reference.
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
WITH first_rows AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY client_code, order_ref, sample_ref
               ORDER BY line_no
           ) AS row_num
    FROM valid_orders
)
SELECT v.file_id, v.line_no, v.client_code, 'sample_conflict',
       'Sample ' || v.sample_ref || ' was already given with other details'
FROM valid_orders v
JOIN first_rows f
  ON  f.client_code = v.client_code
  AND f.order_ref   = v.order_ref
  AND f.sample_ref  = v.sample_ref
  AND f.row_num     = 1
LEFT JOIN orders o
  ON  o.client_code = v.client_code
  AND o.order_ref   = v.order_ref
LEFT JOIN samples s
  ON  s.order_id   = o.order_id
  AND s.sample_ref = v.sample_ref
WHERE v.matrix         <> COALESCE(s.matrix,         f.matrix)
   OR v.collected_date <> COALESCE(s.collected_date, f.collected_date)
   OR v.received_date  <> COALESCE(s.received_date,  f.received_date);

-- 9. The same test cannot be ordered twice for one sample
INSERT INTO import_errors (file_id, line_no, client_code, rule, detail)
WITH numbered AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY client_code, order_ref, sample_ref, test_code
               ORDER BY line_no
           ) AS row_num
    FROM valid_orders
)
SELECT n.file_id, n.line_no, n.client_code, 'duplicate',
       n.test_code || ' already ordered for sample ' || n.sample_ref
FROM numbered n
LEFT JOIN orders o
  ON  o.client_code = n.client_code
  AND o.order_ref   = n.order_ref
LEFT JOIN samples s
  ON  s.order_id   = o.order_id
  AND s.sample_ref = n.sample_ref
LEFT JOIN sample_tests st
  ON  st.sample_id = s.sample_id
  AND st.test_code = n.test_code
WHERE n.row_num > 1
   OR st.sample_id IS NOT NULL;
