-- 04_service_user.sql
-- Service user for dbt and Python scripts (key-pair authentication, no password).
-- BEFORE RUNNING: replace <PASTE_PUBLIC_KEY_BODY> with the body of rsa_key.pub
-- (without the BEGIN/END PUBLIC KEY lines).

USE ROLE USERADMIN;

CREATE USER IF NOT EXISTS TELEMETRY_DBT_SVC
TYPE = SERVICE
DEFAULT_ROLE = TELEMETRY_TRANSFORMER
DEFAULT_WAREHOUSE = TRANSFORM_WH
RSA_PUBLIC_KEY='<PASTE_PUBLIC_KEY_BODY>'
COMMENT= 'Service user for dbt and Python scripts (key-pair auth)';

USE ROLE SECURITYADMIN;
GRANT ROLE TELEMETRY_TRANSFORMER TO USER TELEMETRY_DBT_SVC;
