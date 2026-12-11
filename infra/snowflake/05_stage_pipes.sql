-- 05_storage_integration_and_stage.sql
-- Creates the file format and the external stage on the Azure container with the weather files.
-- The stage uses an Azure SAS token (read + list, expires 2027-01-11).
-- BEFORE RUNNING: replace <YOUR_SAS_TOKEN>. Never commit the real token.

-- NOT USED: storage integration. The UC3M tenant requires administrator approval
-- for the consent step, so the stage uses a SAS token instead. Kept for reference.
-- USE ROLE ACCOUNTADMIN;
-- CREATE STORAGE INTEGRATION IF NOT EXISTS AZURE_WEATHER_INT
-- TYPE = EXTERNAL_STAGE
-- STORAGE_PROVIDER = 'AZURE'
-- AZURE_TENANT_ID = '<YOUR_AZURE_TENANT_ID>'
-- STORAGE_ALLOWED_LOCATIONS = ('azure://telemetrystg05122026.blob.core.windows.net/weather/')
-- ENABLED = TRUE;
-- USE ROLE SECURITYADMIN;
-- GRANT USAGE ON INTEGRATION AZURE_WEATHER_INT TO ROLE TELEMETRY_LOADER;

USE ROLE TELEMETRY_LOADER;
USE SCHEMA TELEMETRY.BRONZE;

CREATE FILE FORMAT IF NOT EXISTS WEATHER_JSON_FF
TYPE = JSON;

CREATE OR REPLACE STAGE WEATHER_STAGE
URL = 'azure://telemetrystg05122026.blob.core.windows.net/weather/'
CREDENTIALS = (AZURE_SAS_TOKEN = '<YOUR_SAS_TOKEN>')
FILE_FORMAT = (FORMAT_NAME = WEATHER_JSON_FF);

USE WAREHOUSE LOADING_WH;
LIST @WEATHER_STAGE;

-- To renew the token without recreating the stage:
-- ALTER STAGE WEATHER_STAGE SET CREDENTIALS = (AZURE_SAS_TOKEN = '<NEW_TOKEN>');