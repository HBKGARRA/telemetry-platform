-- 06_bronze_weather.sql
-- Creates the Bronze table for the raw weather JSON and loads it from the external stage.
-- One row per file: the whole JSON goes into RAW (flattened later in dbt).
-- COPY INTO skips files already loaded (load history, 64 days).
-- Default ON_ERROR for COPY INTO is ABORT_STATEMENT (tested with SKIP_FILE and CONTINUE).

USE ROLE TELEMETRY_LOADER;
USE SCHEMA TELEMETRY.BRONZE;

CREATE TABLE IF NOT EXISTS WEATHER_RAW(
    RAW VARIANT NOT NULL,
    SOURCE_FILE VARCHAR NOT NULL,
    SOURCE_ROW INT NOT NULL,
    LOADED_AT TIMESTAMP_LTZ NOT NULL DEFAULT CURRENT_TIMESTAMP()
);

USE WAREHOUSE LOADING_WH;

COPY INTO WEATHER_RAW (RAW, SOURCE_FILE, SOURCE_ROW)
FROM (
    SELECT $1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER
    FROM @WEATHER_STAGE
);