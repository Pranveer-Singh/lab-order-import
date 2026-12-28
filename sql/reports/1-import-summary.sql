-- How did each file do?
SELECT file_name,
       row_count     AS total_rows,
       accepted_rows AS accepted,
       rejected_rows AS rejected,
       ROUND(100.0 * rejected_rows / NULLIF(row_count, 0), 1) AS rejected_pct
FROM import_files
ORDER BY file_name;
