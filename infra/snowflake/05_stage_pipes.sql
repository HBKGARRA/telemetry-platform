-- 05_storage_integration_and_stage.sql
-- Gives Snowflake read access to the Azure container with the weather files,
-- using a storage integration (no keys stored anywhere), and creates the external stage.
-- BEFORE RUNNING: replace <tu Tenant ID> with your Azure tenant ID.
-- Order: 1) create integration  2) manual steps in browser and Azure  3) file format + stage.


USE ROLE ACCOUNTADMIN;

CREATE STORAGE INTEGRATION IF NOT EXISTS AZURE_WEATHER_INT
TYPE = EXTERNAL_STAGE
STORAGE_PROVIDER = 'AZURE'
AZURE_TENANT_ID = '<tu Tenant ID>'
STORAGE_ALLOWED_LOCATIONS = ('azure://telemetrystg05122026.blob.core.windows.net/weather/')
ENABLED = TRUE;

USE ROLE SECURITYADMIN;
GRANT USAGE ON INTEGRATION AZURE_WEATHER_INT TO ROLE TELEMETRY_LOADER;

-- MANUAL STEPS (cannot be done in SQL)
--    a) Run:  DESC STORAGE INTEGRATION AZURE_WEATHER_INT;
--       and note two values: AZURE_CONSENT_URL and AZURE_MULTI_TENANT_APP_NAME.
--    b) Open AZURE_CONSENT_URL in a browser and click Accept.
--       This registers Snowflake's application in the Azure tenant and may need
--       a tenant administrator. If it is blocked, fallback: stage with an
--       Azure SAS token instead of the integration.
--    c) In the Azure portal: storage account > Access control (IAM) > Add role assignment.
--       Role: "Storage Blob Data Reader" (read-only is enough to load data).
--       Assign it to the application named in AZURE_MULTI_TENANT_APP_NAME
--       (use the part before the underscore).
--    d) Wait a few minutes for the permission to propagate.


USE ROLE TELEMETRY_LOADER;
USE SCHEMA TELEMETRY.BRONZE;

CREATE FILE FORMAT IF NOT EXISTS WEATHER_JSON_FF
TYPE = JSON;

CREATE STAGE IF NOT EXISTS WEATHER_STAGE
STORAGE_INTEGRATION = AZURE_WEATHER_INT
URL = 'azure://telemetrystg05122026.blob.core.windows.net/weather/'
FILE_FORMAT = (FORMAT_NAME = WEATHER_JSON_FF);


USE WAREHOUSE LOADING_WH;
LIST @WEATHER_STAGE;
