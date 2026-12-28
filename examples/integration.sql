SELECT * FROM (
    WITH observed AS (
WITH leads (tenant, lead_id, contact_ok) AS (
    SELECT 'east', 'Avery', 1
    UNION ALL SELECT 'east', 'Blair', 1
    UNION ALL SELECT 'east', 'Casey', 1
    UNION ALL SELECT 'east', 'Drew', 0
    UNION ALL SELECT 'east', 'Emery', 1
    UNION ALL SELECT 'west', 'Avery', 1
),
deliveries (tenant, event_id, lead_id, kind, event_day) AS (
    SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e2', 'Blair', 'demo', '2026-06-07'
    UNION ALL SELECT 'east', 'e3', 'Casey', 'reply', '2026-06-01'
    UNION ALL SELECT 'east', 'e4', 'Drew', 'demo', '2026-06-08'
    UNION ALL SELECT 'east', 'e5', 'Emery', 'reply', '2026-06-02'
    UNION ALL SELECT 'east', 'e6', 'Casey', 'demo', '2026-06-09'
    UNION ALL SELECT 'west', 'e1', 'Avery', 'demo', '2026-06-08'
),
expected (tenant, position_no, lead_id, score, badge, replies, demos) AS (
    SELECT 'east', 1, 'Blair', 15, 'HOT', 0, 1
    UNION ALL SELECT 'east', 2, 'Avery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 3, 'Emery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 4, 'Casey', 0, 'OPEN', 0, 0
    UNION ALL SELECT 'west', 1, 'Avery', 15, 'HOT', 0, 1
),
unique_events AS (
    SELECT DISTINCT tenant, event_id, lead_id, kind, event_day
    FROM deliveries
),
conflicts AS (
    SELECT tenant, event_id
    FROM unique_events
    GROUP BY tenant, event_id
    HAVING COUNT(*) > 1
),
counts AS (
    SELECT l.tenant, l.lead_id,
           SUM(CASE WHEN e.kind = 'reply' THEN 1 ELSE 0 END) AS replies,
           SUM(CASE WHEN e.kind = 'demo' THEN 1 ELSE 0 END) AS demos
    FROM leads l
    LEFT JOIN unique_events e
      ON e.tenant = l.tenant AND e.lead_id = l.lead_id
     AND e.event_day BETWEEN '2026-06-02' AND '2026-06-08'
    WHERE l.contact_ok = 1
    GROUP BY l.tenant, l.lead_id
),
scores AS (
    SELECT tenant, lead_id, replies, demos,
           replies * 10 + demos * 15 AS score
    FROM counts
),
actual AS (
    SELECT tenant,
           ROW_NUMBER() OVER (PARTITION BY tenant ORDER BY score DESC, lead_id ASC) AS position_no,
           lead_id, score,
           CASE WHEN score >= 15 THEN 'HOT' ELSE 'OPEN' END AS badge,
           replies, demos
    FROM scores
    WHERE NOT EXISTS (SELECT 1 FROM conflicts)
),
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
    ), wanted AS (
SELECT 'PASS', 'east', 1, 'Blair', 15, 'HOT', 0, 1 UNION ALL SELECT 'PASS', 'east', 2, 'Avery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'PASS', 'east', 3, 'Emery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'PASS', 'east', 4, 'Casey', 0, 'OPEN', 0, 0 UNION ALL SELECT 'PASS', 'west', 1, 'Avery', 15, 'HOT', 0, 1
    )
    SELECT 'v1_correct' AS check_name, CASE WHEN
        (SELECT COUNT(*) FROM observed) = 5
        AND NOT EXISTS (SELECT * FROM wanted EXCEPT SELECT * FROM observed)
        AND NOT EXISTS (SELECT * FROM observed EXCEPT SELECT * FROM wanted)
        THEN 'PASS' ELSE 'FAIL' END AS outcome
)
UNION ALL
SELECT * FROM (
    WITH observed AS (
WITH leads (tenant, lead_id, contact_ok) AS (
    SELECT 'east', 'Avery', 1
    UNION ALL SELECT 'east', 'Blair', 1
    UNION ALL SELECT 'east', 'Casey', 1
    UNION ALL SELECT 'east', 'Drew', 0
    UNION ALL SELECT 'east', 'Emery', 1
    UNION ALL SELECT 'west', 'Avery', 1
),
deliveries (tenant, event_id, lead_id, kind, event_day) AS (
    SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e2', 'Blair', 'demo', '2026-06-07'
    UNION ALL SELECT 'east', 'e3', 'Casey', 'reply', '2026-06-01'
    UNION ALL SELECT 'east', 'e4', 'Drew', 'demo', '2026-06-08'
    UNION ALL SELECT 'east', 'e5', 'Emery', 'reply', '2026-06-02'
    UNION ALL SELECT 'east', 'e6', 'Casey', 'demo', '2026-06-09'
    UNION ALL SELECT 'west', 'e1', 'Avery', 'demo', '2026-06-08'
),
expected (tenant, position_no, lead_id, score, badge, replies, demos) AS (
    SELECT 'east', 1, 'Blair', 15, 'HOT', 0, 1
    UNION ALL SELECT 'east', 2, 'Avery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 3, 'Emery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 4, 'Casey', 0, 'OPEN', 0, 0
    UNION ALL SELECT 'west', 1, 'Avery', 15, 'HOT', 0, 1
),
unique_events AS (
    SELECT DISTINCT tenant, event_id, lead_id, kind, event_day
    FROM deliveries
),
conflicts AS (
    SELECT tenant, event_id
    FROM unique_events
    GROUP BY tenant, event_id
    HAVING COUNT(*) > 1
),
counts AS (
    SELECT l.tenant, l.lead_id,
           SUM(CASE WHEN e.kind = 'reply' THEN 1 ELSE 0 END) AS replies,
           SUM(CASE WHEN e.kind = 'demo' THEN 1 ELSE 0 END) AS demos
    FROM leads l
    LEFT JOIN deliveries e
      ON e.tenant = l.tenant AND e.lead_id = l.lead_id
     AND e.event_day BETWEEN '2026-06-02' AND '2026-06-08'
    WHERE l.contact_ok = 1
    GROUP BY l.tenant, l.lead_id
),
scores AS (
    SELECT tenant, lead_id, replies, demos,
           replies * 10 + demos * 15 AS score
    FROM counts
),
actual AS (
    SELECT tenant,
           ROW_NUMBER() OVER (PARTITION BY tenant ORDER BY score DESC, lead_id ASC) AS position_no,
           lead_id, score,
           CASE WHEN score >= 15 THEN 'HOT' ELSE 'OPEN' END AS badge,
           replies, demos
    FROM scores
    WHERE NOT EXISTS (SELECT 1 FROM conflicts)
),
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
    ), wanted AS (
SELECT 'MISSING', 'east', 1, 'Blair', 15, 'HOT', 0, 1 UNION ALL SELECT 'UNEXPECTED', 'east', 1, 'Avery', 20, 'HOT', 2, 0 UNION ALL SELECT 'MISSING', 'east', 2, 'Avery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'UNEXPECTED', 'east', 2, 'Blair', 15, 'HOT', 0, 1
    )
    SELECT 'v1_replay_bug' AS check_name, CASE WHEN
        (SELECT COUNT(*) FROM observed) = 4
        AND NOT EXISTS (SELECT * FROM wanted EXCEPT SELECT * FROM observed)
        AND NOT EXISTS (SELECT * FROM observed EXCEPT SELECT * FROM wanted)
        THEN 'PASS' ELSE 'FAIL' END AS outcome
)
UNION ALL
SELECT * FROM (
    WITH observed AS (
WITH leads (tenant, lead_id, contact_ok) AS (
    SELECT 'east', 'Avery', 1
    UNION ALL SELECT 'east', 'Blair', 1
    UNION ALL SELECT 'east', 'Casey', 1
    UNION ALL SELECT 'east', 'Drew', 0
    UNION ALL SELECT 'east', 'Emery', 1
    UNION ALL SELECT 'west', 'Avery', 1
),
deliveries (tenant, event_id, lead_id, kind, event_day) AS (
    SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e2', 'Blair', 'demo', '2026-06-07'
    UNION ALL SELECT 'east', 'e3', 'Casey', 'reply', '2026-06-01'
    UNION ALL SELECT 'east', 'e4', 'Drew', 'demo', '2026-06-08'
    UNION ALL SELECT 'east', 'e5', 'Emery', 'reply', '2026-06-02'
    UNION ALL SELECT 'east', 'e6', 'Casey', 'demo', '2026-06-09'
    UNION ALL SELECT 'west', 'e1', 'Avery', 'demo', '2026-06-08'
),
expected (tenant, position_no, lead_id, score, badge, replies, demos) AS (
    SELECT 'east', 1, 'Avery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 2, 'Emery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 3, 'Blair', 8, 'OPEN', 0, 1
    UNION ALL SELECT 'east', 4, 'Casey', 0, 'OPEN', 0, 0
    UNION ALL SELECT 'west', 1, 'Avery', 8, 'OPEN', 0, 1
),
unique_events AS (
    SELECT DISTINCT tenant, event_id, lead_id, kind, event_day
    FROM deliveries
),
conflicts AS (
    SELECT tenant, event_id
    FROM unique_events
    GROUP BY tenant, event_id
    HAVING COUNT(*) > 1
),
counts AS (
    SELECT l.tenant, l.lead_id,
           SUM(CASE WHEN e.kind = 'reply' THEN 1 ELSE 0 END) AS replies,
           SUM(CASE WHEN e.kind = 'demo' THEN 1 ELSE 0 END) AS demos
    FROM leads l
    LEFT JOIN unique_events e
      ON e.tenant = l.tenant AND e.lead_id = l.lead_id
     AND e.event_day BETWEEN '2026-06-02' AND '2026-06-08'
    WHERE l.contact_ok = 1
    GROUP BY l.tenant, l.lead_id
),
scores AS (
    SELECT tenant, lead_id, replies, demos,
           replies * 10 + demos * 8 AS score
    FROM counts
),
actual AS (
    SELECT tenant,
           ROW_NUMBER() OVER (PARTITION BY tenant ORDER BY score DESC, lead_id ASC) AS position_no,
           lead_id, score,
           CASE WHEN score >= 15 THEN 'HOT' ELSE 'OPEN' END AS badge,
           replies, demos
    FROM scores
    WHERE NOT EXISTS (SELECT 1 FROM conflicts)
),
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
    ), wanted AS (
SELECT 'PASS', 'east', 1, 'Avery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'PASS', 'east', 2, 'Emery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'PASS', 'east', 3, 'Blair', 8, 'OPEN', 0, 1 UNION ALL SELECT 'PASS', 'east', 4, 'Casey', 0, 'OPEN', 0, 0 UNION ALL SELECT 'PASS', 'west', 1, 'Avery', 8, 'OPEN', 0, 1
    )
    SELECT 'v2_correct' AS check_name, CASE WHEN
        (SELECT COUNT(*) FROM observed) = 5
        AND NOT EXISTS (SELECT * FROM wanted EXCEPT SELECT * FROM observed)
        AND NOT EXISTS (SELECT * FROM observed EXCEPT SELECT * FROM wanted)
        THEN 'PASS' ELSE 'FAIL' END AS outcome
)
UNION ALL
SELECT * FROM (
    WITH observed AS (
WITH leads (tenant, lead_id, contact_ok) AS (
    SELECT 'east', 'Avery', 1
    UNION ALL SELECT 'east', 'Blair', 1
    UNION ALL SELECT 'east', 'Casey', 1
    UNION ALL SELECT 'east', 'Drew', 0
    UNION ALL SELECT 'east', 'Emery', 1
    UNION ALL SELECT 'west', 'Avery', 1
),
deliveries (tenant, event_id, lead_id, kind, event_day) AS (
    SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e1', 'Avery', 'reply', '2026-06-08'
    UNION ALL SELECT 'east', 'e2', 'Blair', 'demo', '2026-06-07'
    UNION ALL SELECT 'east', 'e3', 'Casey', 'reply', '2026-06-01'
    UNION ALL SELECT 'east', 'e4', 'Drew', 'demo', '2026-06-08'
    UNION ALL SELECT 'east', 'e5', 'Emery', 'reply', '2026-06-02'
    UNION ALL SELECT 'east', 'e6', 'Casey', 'demo', '2026-06-09'
    UNION ALL SELECT 'west', 'e1', 'Avery', 'demo', '2026-06-08'
),
expected (tenant, position_no, lead_id, score, badge, replies, demos) AS (
    SELECT 'east', 1, 'Avery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 2, 'Emery', 10, 'OPEN', 1, 0
    UNION ALL SELECT 'east', 3, 'Blair', 8, 'OPEN', 0, 1
    UNION ALL SELECT 'east', 4, 'Casey', 0, 'OPEN', 0, 0
    UNION ALL SELECT 'west', 1, 'Avery', 8, 'OPEN', 0, 1
),
unique_events AS (
    SELECT DISTINCT tenant, event_id, lead_id, kind, event_day
    FROM deliveries
),
conflicts AS (
    SELECT tenant, event_id
    FROM unique_events
    GROUP BY tenant, event_id
    HAVING COUNT(*) > 1
),
counts AS (
    SELECT l.tenant, l.lead_id,
           SUM(CASE WHEN e.kind = 'reply' THEN 1 ELSE 0 END) AS replies,
           SUM(CASE WHEN e.kind = 'demo' THEN 1 ELSE 0 END) AS demos
    FROM leads l
    LEFT JOIN deliveries e
      ON e.tenant = l.tenant AND e.lead_id = l.lead_id
     AND e.event_day BETWEEN '2026-06-02' AND '2026-06-08'
    WHERE l.contact_ok = 1
    GROUP BY l.tenant, l.lead_id
),
scores AS (
    SELECT tenant, lead_id, replies, demos,
           replies * 10 + demos * 8 AS score
    FROM counts
),
actual AS (
    SELECT tenant,
           ROW_NUMBER() OVER (PARTITION BY tenant ORDER BY score DESC, lead_id ASC) AS position_no,
           lead_id, score,
           CASE WHEN score >= 15 THEN 'HOT' ELSE 'OPEN' END AS badge,
           replies, demos
    FROM scores
    WHERE NOT EXISTS (SELECT 1 FROM conflicts)
),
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
    ), wanted AS (
SELECT 'MISSING', 'east', 1, 'Avery', 10, 'OPEN', 1, 0 UNION ALL SELECT 'UNEXPECTED', 'east', 1, 'Avery', 20, 'HOT', 2, 0
    )
    SELECT 'v2_replay_bug' AS check_name, CASE WHEN
        (SELECT COUNT(*) FROM observed) = 2
        AND NOT EXISTS (SELECT * FROM wanted EXCEPT SELECT * FROM observed)
        AND NOT EXISTS (SELECT * FROM observed EXCEPT SELECT * FROM wanted)
        THEN 'PASS' ELSE 'FAIL' END AS outcome
);
