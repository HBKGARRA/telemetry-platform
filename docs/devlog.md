## 2026-11-28 (plan: Mon 30 Nov) — Producer v1
- Done: producer reads train_FD001 with Polars (the file has two empty trailing columns I had to drop), builds one JSON event per row with `row_to_event`, and prints them at a configurable rate (`--rate`, using argparse and sleep).
- Hard part: understanding the argparse + main flow, and realising the dataset is ordered engine by engine, not by time.
- Decision: events are emitted sorted by cycle and then by engine so it looks like a fleet running at once, and `event_time` is the real send time so latency can be measured later.
## 2026-11-29 (plan: Tue 1 Dec) — Redpanda and Kafka producer
- Done: Redpanda and Redpanda Console running with Docker Compose (`ingestion/docker-compose.yml`), topic `sensor-readings` created, and the producer now sends each event to it with `confluent-kafka`, keyed by `machine_id`.
- Hard part: Docker was new to me. My first `docker compose up` failed because I ran it from a folder without the compose file, and I had to understand why the broker has an internal and an external address.
- Decision: the producer connects through the external address (`localhost:19092`), and `producer.flush()` goes in a `finally` block so no message is lost when I stop it with Ctrl+C. Rerunning the producer appends duplicates to the topic, so I will deduplicate in dbt.
## 2026-12-01 (plan: Wed 2 Dec) — Robust producer
- Done: producer settings (topic, broker, data path, rate) now come from `.env` with defaults, and the CLI `--rate` overrides the `.env` value. I replaced the prints with `logging` (one line every 1000 messages), added a delivery callback, a `--loop` flag for endless replays, and a pytest unit test for `row_to_event`.
- Hard part: understanding why `.env` exists and how `load_dotenv()` and `os.getenv` fit together (values always arrive as text, so `RATE` needs `float()`). I also learned that `produce()` only queues the message, so with the broker down errors are not instant.
- Decision: priority is CLI, then `.env`, then the default in the code. I set `message.timeout.ms=5000` so a dead broker shows errors in seconds instead of five minutes, and the producer is created once before the loop. In loop mode the same `machine_id`/`cycle` repeats with a new `event_time`, so I will deduplicate in dbt.
## 2026-12-02 (plan: Thu 3 Dec) — Weather loader
- Done: `weather_loader.py` calls the Open-Meteo forecast API for 5 cities (one request per city and day) and saves the raw JSON as `city=<city>/date=<day>/weather.json`, adding `city` and `fetched_at`. It retries up to 3 times with growing waits, and `--days` and the output folder are configurable.
- Hard part: realising that `requests.get` returns a Response object (the JSON is inside `.json()`), and understanding Hive-style partitions as just folder names that carry the city and date. Also bugs in the retry loop: the last-attempt check and the wait formula.
- Decision: keep the raw API response (Bronze) and flatten it later in dbt, ask for UTC hours (no timezone parameter) to match `event_time`, and overwrite the same file on rerun so the loader is idempotent.
## 2026-12-05 (plan: Fri 4 Dec) — Azure Blob upload
- Done: Created Azure storage account and private container in Canada Central; weather loader now uploads partitioned files (city=/date=) with --upload.
- Hard part: Azure for Students region policy limited the allowed regions, and the storage account name was already taken; also an inverted if/else made the upload block fail without the flag.
- Decision: Canada Central because it is the closest Azure region both allowed by my subscription and supported by Snowflake; uploads overwrite blobs, so reruns are idempotent.
## 2026-12-07 (plan: Mon 7 Dec) — Snowflake infrastructure design
- Done: Wrote the Snowflake setup scripts (roles, warehouses with resource monitors, database and schemas with privileges) and the architecture diagram v1; nothing executed yet.
- Hard part: Resource monitor syntax and the privilege model (USAGE on database and schema, future grants), plus several copy-paste mistakes in the scripts.
- Decision: One TELEMETRY database with BRONZE/SILVER/GOLD schemas (easy to clone for dev and CI), one XS warehouse and one low-quota monitor per workload, and TELEMETRY_ADMIN as owner granted to SYSADMIN.
## 2026-12-08 (plan: holiday, work pulled forward) — Keys, seeds and Snowflake scripts
- Done: Generated the RSA key pair for the Snowflake service user (kept outside the repo, *.p8 and *.pem gitignored), fixed the GitHub workflow scope so CI files can be pushed, created the plants and machines seeds, and wrote the Snowflake scripts for the dbt service user (key-pair auth) and the Azure storage integration with its external stage, checking them against the docs.
- Hard part: The Entra ID page was blocked for my student tenant, so I found the tenant ID another way; the storage integration also needs a consent step in Azure that a university tenant may block, so I documented a SAS-token fallback.
- Decision: 20 engines per plant in contiguous blocks (a modeling decision, not real data), one service user per workload, and creating the Snowflake trial on 9 Dec to keep the full 30 days.
## 2026-12-09 (plan: Wed 9 Dec) — Snowflake account and base infrastructure

- Done: Created the trial account (Enterprise, Azure, Canada Central), enabled MFA, and ran scripts 01–03 in order: 4 custom roles under SYSADMIN, 3 XS warehouses with auto-suspend 60 s and one resource monitor each (10 credits), database TELEMETRY with BRONZE/SILVER/GOLD schemas and role grants. Verified with SHOW ROLES, SHOW WAREHOUSES, SHOW SCHEMAS and SHOW FUTURE GRANTS.
- Hard part: The first sign-up silently put the account on AWS Paris, and the form had not asked for a cloud. Auto-ingest Snowpipe from Azure Blob needs an Azure-hosted account, so I re-created the trial and chose Azure Canada Central explicitly, in the same region as the storage account.
- Decision: Left the AWS trial to expire. Noted that default warehouses (COMPUTE_WH, 10 min auto-suspend) have no monitor, and that query acceleration is enabled by default on the account; both to review later. Script 04 (service user) moved to tomorrow.
## 2026-12-10 (plan: Thu 10 Dec) — Service user and key-pair connection

- Done: Created the service user TELEMETRY_DBT_SVC (TYPE = SERVICE, no password, key-pair auth, default role TELEMETRY_TRANSFORMER, default warehouse TRANSFORM_WH). Wrote scripts/check_snowflake.py, which connects with snowflake-connector-python and returns the current user, role and warehouse. Added the three SNOWFLAKE_* variables to .env.example.
- Hard part: The connector does not take the PEM file directly; it needs the private key as DER bytes in PKCS8 format. I load the .p8 with cryptography and convert it with private_bytes. I also opened the connection twice by mistake, which left one unclosed; fixed with a single connection inside try/finally.
- Decision: Only the public key lives in Snowflake; the private key stays outside the repo (~/.snowflake) and the repo script keeps a placeholder for the public key. No password anywhere for the service user.
## 2026-12-11 (plan: Fri 11 Dec) — External stage on Azure with a SAS token

- Done: Created the file format WEATHER_JSON_FF and the external stage WEATHER_STAGE in TELEMETRY.BRONZE, pointing to the Azure container with the weather files. `LIST @WEATHER_STAGE` shows the files uploaded by the weather loader.
- Hard part: The storage integration consent was blocked. The Azure tenant belongs to the university (UC3M) and the Snowflake application needs administrator approval, so the integration could not be completed. The CREATE STAGE failed with "Error authenticating with Azure" until I dropped that route.
- Decision: Switched to a stage with an Azure SAS token (read + list only, expires 2027-01-11, signed with the account key). The token lives only in Snowflake, never in the repo; the script keeps a placeholder. The storage integration code stays commented in the script for reference. Risk: Snowpipe auto-ingest from Azure also needs a consent in the same tenant, so the Tuesday task may need a fallback (scheduled task with COPY INTO).
## 2026-12-12 (plan: Mon 14 Dec) — Bronze weather table and first COPY INTO

- Done: Created BRONZE.WEATHER_RAW (VARIANT payload plus source file, source row and load timestamp) and loaded the 20 weather files from the external stage with COPY INTO from a SELECT with METADATA$FILENAME and METADATA$FILE_ROW_NUMBER. Each file is one row. Re-running the COPY loads nothing because of the load history (64 days).
- Hard part: Testing ON_ERROR with a deliberately broken JSON file (valid, invalid, valid lines). ABORT_STATEMENT fails the whole statement; CONTINUE loads the 2 good rows (PARTIALLY_LOADED, and counts 4 errors for the 4 tokens of the bad line); SKIP_FILE discards the whole file (LOAD_FAILED). Re-testing a file already in the load history needs FORCE = TRUE.
- Decision: Keep the default ABORT_STATEMENT for manual loads so bad data never loads silently, and clean test rows and files afterwards. Remember that the default for Snowpipe is SKIP_FILE.

## 2026-12-15 (plan: Tue 15 Dec) — Hourly load task instead of Snowpipe auto-ingest

- Done: Created LOAD_WEATHER_TASK, an hourly task on LOADING_WH that runs the COPY INTO from the external stage into BRONZE.WEATHER_RAW. Tested by uploading a new file to the container and running EXECUTE TASK: the row appeared without a manual COPY, and the task history shows SUCCEEDED. Cleaned the test file and row afterwards.
- Hard part: Snowpipe auto-ingest needs a notification integration, and its Azure consent is blocked by the university tenant (administrator approval), the same wall as the storage integration. The task then failed with "stage does not exist or not authorized": the stage was owned by ACCOUNTADMIN. It worked in worksheets only because Snowsight enables secondary roles by default, and a task runs with its owner role alone. Fixed by transferring ownership of the stage to TELEMETRY_LOADER; I now test permissions with USE SECONDARY ROLES NONE.
- Decision: Use a scheduled task (60 min, about 0.8 credits/day) as the batch loading path and keep it suspended when idle. Trade-off versus Snowpipe: files are picked up hourly instead of within seconds, and the warehouse wakes up on each run.
## 2026-12-16 (plan: Wed 16 Dec) — dbt connected to Snowflake, first staging model

- Done: dbt project wired by hand in `dbt/` (the repo already had an empty `dbt_project.yml`), `profiles.yml` kept outside the repo with key-pair auth and env vars. Declared the Bronze weather source with freshness (reports ERROR STALE while the load task is suspended, as expected). Built `stg_weather`: flattens the hourly arrays with `LATERAL FLATTEN` and keeps the latest fetch per city and hour. Result: 480 rows, 5 cities, no duplicates. `dbt build` also loaded the `machines` (100) and `plants` (5) seeds.
- Hard part: `dbt init` silently did nothing because an empty `dbt_project.yml` already existed; pip had installed a 1.13 beta, so I pinned dbt below 1.13; and dbt 1.12 asked me to sign in to the third-party dbt State service on every build. The `--no-manage-state` flag does not exist in 1.12.8, so I disabled it with `DBT_ENGINE_MANAGE_STATE=false`.
- Decision: one row per city and hour in Silver, flattened by array index. No custom schema yet: dbt would build `SILVER_SILVER`, so that waits for the macro that overrides schema naming when Gold arrives. Data gap noticed (one day missing between Dec 2 and 6), to be documented as a limitation.

## 2026-12-17 (plan: Thu 17 Dec) — dbt tests on weather staging and seeds

- Done: added 10 data tests (not_null, unique, relationships) across `stg_weather`, `plants` and `machines`, so the chain machine → plant → city → weather cannot break silently. Set materializations by layer in `dbt_project.yml` (staging and intermediate as views, marts as tables). `dbt build` now runs 2 seeds, 1 view and the tests: PASS=13, no failures.
- Hard part: YAML indentation (the `arguments` block has to be nested under `relationships`), and being clear about where `unique` belongs: only on columns that identify a row, never on `city` in the weather model (many hours per city) or on `plant_id` in `machines` (about 20 machines per plant, that one needs a relationship test instead).
- Decision: one properties file per folder (`_models.yml` in staging, `_seeds.yml` in seeds). Range tests and a unique (city, hour) test wait for `dbt_utils`. The machine-to-plant assignment is a modeling choice, not real data, and goes into the README as such.