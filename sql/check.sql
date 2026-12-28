missing_rows AS (
    SELECT * FROM expected
    EXCEPT
    SELECT * FROM actual
),
extra_rows AS (
    SELECT * FROM actual
    EXCEPT
    SELECT * FROM expected
),
comparison AS (
    SELECT 'MISSING' AS result, m.* FROM missing_rows m
    UNION ALL
    SELECT 'UNEXPECTED', x.* FROM extra_rows x
    UNION ALL
    SELECT 'PASS', a.* FROM actual a
    WHERE NOT EXISTS (SELECT 1 FROM missing_rows)
      AND NOT EXISTS (SELECT 1 FROM extra_rows)
      AND NOT EXISTS (SELECT 1 FROM conflicts)
)
SELECT * FROM comparison WHERE NOT EXISTS (SELECT 1 FROM conflicts)
UNION ALL
SELECT 'CONFLICT', tenant, 0, event_id, 0, 'STOP', 0, 0 FROM conflicts
ORDER BY 2, 3, 1
