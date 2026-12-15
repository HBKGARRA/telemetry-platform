-- 07_weather_task.sql
-- Loads new weather files from the external stage into BRONZE.WEATHER_RAW every hour.
-- Used instead of Snowpipe auto-ingest: Azure event notifications need a notification
-- integration, and its consent requires UC3M tenant administrator approval (blocked).
-- Prerequisite: WEATHER_STAGE and WEATHER_JSON_FF must be OWNED by TELEMETRY_LOADER.
-- A task runs with its owner role only (no secondary roles), unlike a worksheet.
-- If the stage was created by another role, fix it with:
--   GRANT OWNERSHIP ON STAGE TELEMETRY.BRONZE.WEATHER_STAGE
--     TO ROLE TELEMETRY_LOADER COPY CURRENT GRANTS;

USE ROLE ACCOUNTADMIN;
GRANT EXECUTE TASK ON ACCOUNT TO ROLE TELEMETRY_LOADER;

USE ROLE TELEMETRY_ADMIN;
GRANT CREATE TASK ON SCHEMA TELEMETRY.BRONZE TO ROLE TELEMETRY_LOADER;

USE ROLE TELEMETRY_LOADER;
USE SCHEMA TELEMETRY.BRONZE;

CREATE OR REPLACE TASK LOAD_WEATHER_TASK
  WAREHOUSE = LOADING_WH
  SCHEDULE = '60 MINUTE'
AS
COPY INTO WEATHER_RAW (RAW, SOURCE_FILE, SOURCE_ROW)
FROM (
    SELECT $1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER
    FROM @WEATHER_STAGE
);

-- Tasks are created suspended. Resume only when needed (about 0.8 credits/day hourly).
-- ALTER TASK LOAD_WEATHER_TASK RESUME;
-- ALTER TASK LOAD_WEATHER_TASK SUSPEND;

-- Manual run for testing, then check the result:
-- EXECUTE TASK LOAD_WEATHER_TASK;
-- SELECT NAME, STATE, ERROR_MESSAGE, SCHEDULED_TIME
-- FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'LOAD_WEATHER_TASK'))
-- ORDER BY SCHEDULED_TIME DESC;