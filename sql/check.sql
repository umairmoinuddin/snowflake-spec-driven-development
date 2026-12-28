all_rows AS (
    SELECT 'EXPECTED' AS origin, tenant, position_no, lead_id FROM expected
    UNION ALL
    SELECT 'ACTUAL', tenant, position_no, lead_id FROM actual
),
invalid_keys AS (
    SELECT DISTINCT origin, tenant, position_no, lead_id
    FROM (
        SELECT all_rows.*,
               COUNT(*) OVER (PARTITION BY origin, tenant, position_no) AS rank_count,
               COUNT(*) OVER (PARTITION BY origin, tenant, lead_id) AS lead_count
        FROM all_rows
    ) checked
    WHERE rank_count > 1 OR lead_count > 1
),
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
    SELECT 'DUPLICATE_' || origin, tenant, position_no, lead_id, 0, 'STOP', 0, 0
    FROM invalid_keys
    UNION ALL
    SELECT 'PASS', a.* FROM actual a
    WHERE NOT EXISTS (SELECT 1 FROM missing_rows)
      AND NOT EXISTS (SELECT 1 FROM extra_rows)
      AND NOT EXISTS (SELECT 1 FROM invalid_keys)
      AND (SELECT COUNT(*) FROM expected) = (SELECT COUNT(*) FROM actual)
      AND NOT EXISTS (SELECT 1 FROM conflicts)
)
SELECT * FROM comparison WHERE NOT EXISTS (SELECT 1 FROM conflicts)
UNION ALL
SELECT 'CONFLICT', tenant, 0, event_id, 0, 'STOP', 0, 0 FROM conflicts
ORDER BY 2, 3, 1
