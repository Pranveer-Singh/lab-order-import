-- What goes wrong most often? One row can break more than one rule.
SELECT rule,
       COUNT(*)                AS times_broken,
       COUNT(DISTINCT file_id) AS files_affected
FROM import_errors
GROUP BY rule
ORDER BY times_broken DESC, rule;
