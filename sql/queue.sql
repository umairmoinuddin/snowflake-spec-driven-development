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
     AND e.event_day BETWEEN {start_day} AND {end_day}
    WHERE l.contact_ok = 1
    GROUP BY l.tenant, l.lead_id
),
scores AS (
    SELECT tenant, lead_id, replies, demos,
           replies * {reply} + demos * {demo} AS score
    FROM counts
),
actual AS (
    SELECT tenant,
           ROW_NUMBER() OVER (PARTITION BY tenant ORDER BY score DESC, lead_id ASC) AS position_no,
           lead_id, score,
           CASE WHEN score >= {hot} THEN 'HOT' ELSE 'OPEN' END AS badge,
           replies, demos
    FROM scores
    WHERE NOT EXISTS (SELECT 1 FROM conflicts)
)
