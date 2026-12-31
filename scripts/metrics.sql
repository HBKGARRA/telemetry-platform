-- Streaming metrics: Kafka -> Kafka Connect (Snowpipe Streaming) -> Snowflake
-- Run in Snowsight, selecting one block at a time.

USE SECONDARY ROLES NONE;
USE ROLE TELEMETRY_ADMIN;
USE WAREHOUSE ANALYTICS_WH;

-- Parameters of the measured run (UTC, same timezone as event_time).
-- run_start: before the producer started, so older rows are excluded.
-- pause_start: just before the connector was paused (use any time before it).
SET run_start   = '2026-12-27 00:00:00';
SET pause_start = '2026-12-27 22:29:50';

-- 1) Throughput and Kafka -> connector lag, before vs. after the pause.
--    loaded_at is the connector push time, so rows produced during the pause
--    include the paused time in their lag. That is why the two phases are split.
SELECT
  CASE WHEN event_time < TO_TIMESTAMP_NTZ($pause_start)
       THEN '1_before_pause'
       ELSE '2_pause_and_recovery' END AS phase,
  COUNT(*) AS row_count,
  ROUND(COUNT(*) / NULLIF(DATEDIFF('second', MIN(event_time), MAX(event_time)), 0), 2) AS rows_per_s,
  APPROX_PERCENTILE(DATEDIFF('millisecond', event_time, loaded_at), 0.5)  AS p50_ms,
  APPROX_PERCENTILE(DATEDIFF('millisecond', event_time, loaded_at), 0.95) AS p95_ms,
  MAX(DATEDIFF('millisecond', event_time, loaded_at)) AS max_ms
FROM TELEMETRY.SILVER.STG_READINGS
WHERE event_time >= TO_TIMESTAMP_NTZ($run_start)
GROUP BY 1
ORDER BY 1;

-- 2) Age of the newest visible row (approximate end-to-end latency).
--    Run it about 10 times, a few seconds apart, while the producer is running.
--    SYSDATE() returns UTC. Includes clock skew between laptop and Snowflake.
SELECT MAX(event_time) AS latest_row,
       DATEDIFF('millisecond', MAX(event_time), SYSDATE()) AS age_ms
FROM TELEMETRY.BRONZE.READINGS_RAW;

-- 3) Loss and duplicate check (single partition).
--    row_count = distinct_offsets = expected_offsets  =>  no gaps, no duplicates.
SELECT COUNT(*) AS row_count,
       COUNT(DISTINCT RECORD_METADATA:offset::number) AS distinct_offsets,
       MAX(RECORD_METADATA:offset::number) - MIN(RECORD_METADATA:offset::number) + 1 AS expected_offsets
FROM TELEMETRY.BRONZE.READINGS_RAW;