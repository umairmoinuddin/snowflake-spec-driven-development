-- Use the same selected database as the sandbox runner.
-- Monitor aggregate SELECT statistics only. Exclude raw query text and identities.
SELECT DATE_TRUNC('hour', start_time) AS hour_in_session_time_zone,
       COUNT(*) AS selects,
       SUM(IFF(UPPER(execution_status) = 'SUCCESS', 0, 1)) AS failures,
       MEDIAN(total_elapsed_time) AS median_ms,
       PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY total_elapsed_time) AS p95_ms,
       SUM(bytes_scanned) AS scanned_bytes,
       SUM(queued_overload_time) AS overload_ms
FROM TABLE(INFORMATION_SCHEMA.QUERY_HISTORY(
    END_TIME_RANGE_START => DATEADD('hour', -24, CURRENT_TIMESTAMP()),
    RESULT_LIMIT => 10000
))
WHERE query_tag = 'relay_integration' AND query_type = 'SELECT'
GROUP BY 1 ORDER BY 1 DESC;
