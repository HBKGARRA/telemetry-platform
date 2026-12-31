## 2026-11-28 (plan: Mon 30 Nov) - Producer v1
- Done: producer reads train_FD001 with Polars (the file has two empty trailing columns I had to drop), builds one JSON event per row with `row_to_event`, and prints them at a configurable rate (`--rate`, using argparse and sleep).
- Hard part: understanding the argparse + main flow, and realising the dataset is ordered engine by engine, not by time.
- Decision: events are emitted sorted by cycle and then by engine so it looks like a fleet running at once, and `event_time` is the real send time so latency can be measured later.
## 2026-11-29 (plan: Tue 1 Dec) - Redpanda and Kafka producer
- Done: Redpanda and Redpanda Console running with Docker Compose (`ingestion/docker-compose.yml`), topic `sensor-readings` created, and the producer now sends each event to it with `confluent-kafka`, keyed by `machine_id`.
- Hard part: Docker was new to me. My first `docker compose up` failed because I ran it from a folder without the compose file, and I had to understand why the broker has an internal and an external address.
- Decision: the producer connects through the external address (`localhost:19092`), and `producer.flush()` goes in a `finally` block so no message is lost when I stop it with Ctrl+C. Rerunning the producer appends duplicates to the topic, so I will deduplicate in dbt.
## 2026-12-01 (plan: Wed 2 Dec) - Robust producer
- Done: producer settings (topic, broker, data path, rate) now come from `.env` with defaults, and the CLI `--rate` overrides the `.env` value. I replaced the prints with `logging` (one line every 1000 messages), added a delivery callback, a `--loop` flag for endless replays, and a pytest unit test for `row_to_event`.
- Hard part: understanding why `.env` exists and how `load_dotenv()` and `os.getenv` fit together (values always arrive as text, so `RATE` needs `float()`). I also learned that `produce()` only queues the message, so with the broker down errors are not instant.
- Decision: priority is CLI, then `.env`, then the default in the code. I set `message.timeout.ms=5000` so a dead broker shows errors in seconds instead of five minutes, and the producer is created once before the loop. In loop mode the same `machine_id`/`cycle` repeats with a new `event_time`, so I will deduplicate in dbt.
## 2026-12-02 (plan: Thu 3 Dec) - Weather loader
- Done: `weather_loader.py` calls the Open-Meteo forecast API for 5 cities (one request per city and day) and saves the raw JSON as `city=<city>/date=<day>/weather.json`, adding `city` and `fetched_at`. It retries up to 3 times with growing waits, and `--days` and the output folder are configurable.
- Hard part: realising that `requests.get` returns a Response object (the JSON is inside `.json()`), and understanding Hive-style partitions as just folder names that carry the city and date. Also bugs in the retry loop: the last-attempt check and the wait formula.
- Decision: keep the raw API response (Bronze) and flatten it later in dbt, ask for UTC hours (no timezone parameter) to match `event_time`, and overwrite the same file on rerun so the loader is idempotent.
## 2026-12-05 (plan: Fri 4 Dec) - Azure Blob upload
- Done: Created Azure storage account and private container in Canada Central. The weather loader now uploads partitioned files (city=/date=) with --upload.
- Hard part: Azure for Students region policy limited the allowed regions, and the storage account name was already taken. Also an inverted if/else made the upload block fail without the flag.
- Decision: Canada Central because it is the closest Azure region both allowed by my subscription and supported by Snowflake. Uploads overwrite blobs, so reruns are idempotent.
## 2026-12-07 (plan: Mon 7 Dec) - Snowflake infrastructure design
- Done: Wrote the Snowflake setup scripts (roles, warehouses with resource monitors, database and schemas with privileges) and the architecture diagram v1. Nothing executed yet.
- Hard part: Resource monitor syntax and the privilege model (USAGE on database and schema, future grants), plus several copy-paste mistakes in the scripts.
- Decision: One TELEMETRY database with BRONZE/SILVER/GOLD schemas (easy to clone for dev and CI), one XS warehouse and one low-quota monitor per workload, and TELEMETRY_ADMIN as owner granted to SYSADMIN.
## 2026-12-08 (plan: holiday, work pulled forward) - Keys, seeds and Snowflake scripts
- Done: Generated the RSA key pair for the Snowflake service user (kept outside the repo, *.p8 and *.pem gitignored), fixed the GitHub workflow scope so CI files can be pushed, created the plants and machines seeds, and wrote the Snowflake scripts for the dbt service user (key-pair auth) and the Azure storage integration with its external stage, checking them against the docs.
- Hard part: The Entra ID page was blocked for my student tenant, so I found the tenant ID another way. The storage integration also needs a consent step in Azure that a university tenant may block, so I documented a SAS-token fallback.
- Decision: 20 engines per plant in contiguous blocks (a modeling decision, not real data), one service user per workload, and creating the Snowflake trial on 9 Dec to keep the full 30 days.
## 2026-12-09 (plan: Wed 9 Dec) - Snowflake account and base infrastructure

- Done: Created the trial account (Enterprise, Azure, Canada Central), enabled MFA, and ran scripts 01 to 03 in order: 4 custom roles under SYSADMIN, 3 XS warehouses with auto-suspend 60 s and one resource monitor each (10 credits), database TELEMETRY with BRONZE/SILVER/GOLD schemas and role grants. Verified with SHOW ROLES, SHOW WAREHOUSES, SHOW SCHEMAS and SHOW FUTURE GRANTS.
- Hard part: The first sign-up silently put the account on AWS Paris, and the form had not asked for a cloud. Auto-ingest Snowpipe from Azure Blob needs an Azure-hosted account, so I re-created the trial and chose Azure Canada Central explicitly, in the same region as the storage account.
- Decision: Left the AWS trial to expire. Noted that default warehouses (COMPUTE_WH, 10 min auto-suspend) have no monitor, and that query acceleration is enabled by default on the account. Both need a review later. Script 04 (service user) moved to tomorrow.
## 2026-12-10 (plan: Thu 10 Dec) - Service user and key-pair connection

- Done: Created the service user TELEMETRY_DBT_SVC (TYPE = SERVICE, no password, key-pair auth, default role TELEMETRY_TRANSFORMER, default warehouse TRANSFORM_WH). Wrote scripts/check_snowflake.py, which connects with snowflake-connector-python and returns the current user, role and warehouse. Added the three SNOWFLAKE_* variables to .env.example.
- Hard part: The connector does not take the PEM file directly. It needs the private key as DER bytes in PKCS8 format. I load the .p8 with cryptography and convert it with private_bytes. I also opened the connection twice by mistake, which left one unclosed. Fixed with a single connection inside try/finally.
- Decision: Only the public key lives in Snowflake. The private key stays outside the repo (~/.snowflake) and the repo script keeps a placeholder for the public key. No password anywhere for the service user.
## 2026-12-11 (plan: Fri 11 Dec) - External stage on Azure with a SAS token

- Done: Created the file format WEATHER_JSON_FF and the external stage WEATHER_STAGE in TELEMETRY.BRONZE, pointing to the Azure container with the weather files. `LIST @WEATHER_STAGE` shows the files uploaded by the weather loader.
- Hard part: The storage integration consent was blocked. The Azure tenant belongs to the university (UC3M) and the Snowflake application needs administrator approval, so the integration could not be completed. The CREATE STAGE failed with "Error authenticating with Azure" until I dropped that route.
- Decision: Switched to a stage with an Azure SAS token (read + list only, expires 2027-01-11, signed with the account key). The token lives only in Snowflake, never in the repo. The script keeps a placeholder. The storage integration code stays commented in the script for reference. Risk: Snowpipe auto-ingest from Azure also needs a consent in the same tenant, so the Tuesday task may need a fallback (scheduled task with COPY INTO).
## 2026-12-12 (plan: Mon 14 Dec) - Bronze weather table and first COPY INTO

- Done: Created BRONZE.WEATHER_RAW (VARIANT payload plus source file, source row and load timestamp) and loaded the 20 weather files from the external stage with COPY INTO from a SELECT with METADATA$FILENAME and METADATA$FILE_ROW_NUMBER. Each file is one row. Re-running the COPY loads nothing because of the load history (64 days).
- Hard part: Testing ON_ERROR with a deliberately broken JSON file (valid, invalid, valid lines). ABORT_STATEMENT fails the whole statement. CONTINUE loads the 2 good rows (PARTIALLY_LOADED, and counts 4 errors for the 4 tokens of the bad line). SKIP_FILE discards the whole file (LOAD_FAILED). Re-testing a file already in the load history needs FORCE = TRUE.
- Decision: Keep the default ABORT_STATEMENT for manual loads so bad data never loads silently, and clean test rows and files afterwards. Remember that the default for Snowpipe is SKIP_FILE.

## 2026-12-15 (plan: Tue 15 Dec) - Hourly load task instead of Snowpipe auto-ingest

- Done: Created LOAD_WEATHER_TASK, an hourly task on LOADING_WH that runs the COPY INTO from the external stage into BRONZE.WEATHER_RAW. Tested by uploading a new file to the container and running EXECUTE TASK: the row appeared without a manual COPY, and the task history shows SUCCEEDED. Cleaned the test file and row afterwards.
- Hard part: Snowpipe auto-ingest needs a notification integration, and its Azure consent is blocked by the university tenant (administrator approval), the same wall as the storage integration. The task then failed with "stage does not exist or not authorized": the stage was owned by ACCOUNTADMIN. It worked in worksheets only because Snowsight enables secondary roles by default, and a task runs with its owner role alone. Fixed by transferring ownership of the stage to TELEMETRY_LOADER. I now test permissions with USE SECONDARY ROLES NONE.
- Decision: Use a scheduled task (60 min, about 0.8 credits/day) as the batch loading path and keep it suspended when idle. Trade-off versus Snowpipe: files are picked up hourly instead of within seconds, and the warehouse wakes up on each run.
## 2026-12-16 (plan: Wed 16 Dec) - dbt connected to Snowflake, first staging model

- Done: dbt project wired by hand in `dbt/` (the repo already had an empty `dbt_project.yml`), `profiles.yml` kept outside the repo with key-pair auth and env vars. Declared the Bronze weather source with freshness (reports ERROR STALE while the load task is suspended, as expected). Built `stg_weather`: flattens the hourly arrays with `LATERAL FLATTEN` and keeps the latest fetch per city and hour. Result: 480 rows, 5 cities, no duplicates. `dbt build` also loaded the `machines` (100) and `plants` (5) seeds.
- Hard part: `dbt init` silently did nothing because an empty `dbt_project.yml` already existed. Pip had installed a 1.13 beta, so I pinned dbt below 1.13. dbt 1.12 also asked me to sign in to the third-party dbt State service on every build. The `--no-manage-state` flag does not exist in 1.12.8, so I disabled it with `DBT_ENGINE_MANAGE_STATE=false`.
- Decision: one row per city and hour in Silver, flattened by array index. No custom schema yet: dbt would build `SILVER_SILVER`, so that waits for the macro that overrides schema naming when Gold arrives. Data gap noticed (one day missing between Dec 2 and 6), to be documented as a limitation.

## 2026-12-17 (plan: Thu 17 Dec) - dbt tests on weather staging and seeds

- Done: added 10 data tests (not_null, unique, relationships) across `stg_weather`, `plants` and `machines`, so the chain machine → plant → city → weather cannot break silently. Set materializations by layer in `dbt_project.yml` (staging and intermediate as views, marts as tables). `dbt build` now runs 2 seeds, 1 view and the tests: PASS=13, no failures.
- Hard part: YAML indentation (the `arguments` block has to be nested under `relationships`), and being clear about where `unique` belongs: only on columns that identify a row, never on `city` in the weather model (many hours per city) or on `plant_id` in `machines` (about 20 machines per plant, that one needs a relationship test instead).
- Decision: one properties file per folder (`_models.yml` in staging, `_seeds.yml` in seeds). Range tests and a unique (city, hour) test wait for `dbt_utils`. The machine-to-plant assignment is a modeling choice, not real data, and goes into the README as such.

## 2026-12-21 (plan: Fri 18 + Mon 21 Dec) - Kafka → Snowflake streaming, end to end

- Done: set up the Snowflake side of the Kafka connector (dedicated role `TELEMETRY_KAFKA`, key-pair service user, least-privilege grants on `TELEMETRY.BRONZE`), built a Kafka Connect image with the Snowflake connector (v4, Snowpipe Streaming high-performance) on the Redpanda compose network, and registered the sink. First end-to-end run worked: producer → Redpanda → connector → `BRONZE.READINGS_RAW`, 213 rows with a Kafka-to-connector push lag of ~50-60 ms. dbt's transformer role can already read the table.
- Hard part: privileges had to be granted directly to the connector role (not inherited), the private key had to be passed as a bare key body (no header/footer/line breaks), and openssl was missing on Windows, so I generated the key pair with Python `cryptography`. Key kept out of the repo and read into Connect through a `FileConfigProvider`.
- Decision: separate key pair and service user for the connector, so credentials can be rotated or revoked independently from dbt's. Let the connector auto-create the Bronze table: it produced typed columns (`EVENT_TIME`, `MACHINE_ID`, `CYCLE`) plus `SETTINGS` and `SENSORS` as VARIANT and `RECORD_METADATA`. Silver will unpack the VARIANT. Connect runs locally while the account is in Azure Canada Central, so total latency includes that distance. I'll document it as a limitation.

## 2026-12-27 (plan: Tue 22 + Wed 23 Dec) - stg_readings and first streaming metrics

- Done: built the `stg_readings` staging model over the connector-created `READINGS_RAW` table (unpack the VARIANT settings and sensors with a Jinja loop, type the columns, deduplicate) with 4 data tests, all green. Declared the source with a freshness check, which correctly reports STALE when the producer is stopped. Then measured the streaming path: 2.0 rows/s sustained, Kafka-to-connector lag p50 57 ms / p95 71 ms, newest visible row 3.5-7.0 s old, and pausing the connector for ~14 s under load lost and duplicated nothing (720 rows = 720 distinct offsets).
- Hard part: the connector-created table has no load timestamp, so source freshness needed a SQL expression on the connector push time inside `RECORD_METADATA`. Separating push lag (~57 ms) from real end-to-end visibility (seconds) took two different queries, and the pause inflated the p95, so I split the results into before/after phases.
- Decision: key each reading by topic-partition-offset (`reading_id`) instead of `machine_id` + `cycle`, which repeats when the producer loops over the dataset. This also makes deduplication safe if the connector redelivers. Report latency as a range with its limitations (Connect runs on a laptop, small sample, clock skew) rather than a single number.

## 2026-12-28 (plan: Thu 24 + Mon 28) - Snowpipe REST pipe and incremental windows model

- Done: created `WEATHER_PIPE` (`AUTO_INGEST = FALSE`) with the loader role and tested it with `ALTER PIPE ... REFRESH PREFIX=...`. A new file loaded in under 1 min 34 s including the manual steps. Kept `LOAD_WEATHER_TASK` suspended as a fallback. Wrote `docs/decisions/002-streaming.md`. Built `int_readings_windows` as an incremental model (MERGE on `reading_id`) with a 5-reading rolling mean and a delta vs the previous reading for 6 sensors (Jinja loop, 23 columns), plus 5 tests (`dbt build` 6/6).
- Hard part: windows are wrong if the incremental filter drops the previous readings, because `lag` and `avg` need context. Fixed it by reading with a 10-minute lookback, computing the windows, and only then keeping rows newer than the table max. Verified: 720 rows on the first run, `SUCCESS 0` on the second, 0 null deltas on rows loaded after restarting the producer.
- Decision: the lookback assumes about 50 s between readings of one machine (100 machines at 2 msg/s), which is documented. Snowpipe via REST for weather and Kafka connector for readings. The loader does not call the pipe yet, so files load with `REFRESH`. Known limitation: with the producer in loop mode, the first reading of each lap is compared against the end of the previous lap.

## 2026-12-29 (plan: Tue 29) - Enriched readings model and first macro

- Done: added `int_readings_enriched` (view): readings with rolling features joined to the plant (machines and plants seeds) and to the hourly weather of the plant's city, all with left joins and no extra rows. Wrote my first macro, `rolling_avg`, and moved the rolling mean of `int_readings_windows` into it. The results are identical. Added model tests (`dbt build`: 11 pass, 1 warn).
- Hard part: the new model block in `_models.yml` was indented one level too deep, so dbt attached its tests to the wrong model, and then partial parsing kept the old structure after I fixed it. Running with `--no-partial-parse` forced a clean parse.
- Decision: join weather on city plus `date_trunc('hour', event_time)` (both UTC, as Open-Meteo returns UTC by default). Weather only covers 28 Dec for the readings, so the `temperature_c` not_null test is a warning on purpose and the gap is documented. Weather for the next days must be loaded before the demo.

## 2026-12-30 (plan: Wed 30 Dec + Thu 31 Dec) - Gold marts, dbt docs and dev clone

**Done**
- Loaded 10 days of weather forecast through the Azure and Snowpipe REST path. `STG_WEATHER` now covers the 5 cities until 8 Jan.
- Built `mart_machine_health` (one row per machine: reading counts, sensor means, drift) and `mart_plant_kpis` (one row per plant and hour, with weather).
- Added a `generate_schema_name` macro so `+schema: gold` writes to `TELEMETRY.GOLD` instead of `SILVER_GOLD`.
- 12 tests on the marts (unique, not_null, relationships). Both `dbt build` runs are green, with 1 intentional warning.
- Generated dbt docs and saved the lineage graph to `docs/img/lineage.png`.
- Created `TELEMETRY_DEV` as a zero-copy clone of `TELEMETRY` (1189 readings, same as the source).

**Hard part**
- `ALTER PIPE ... REFRESH` failed with "Table WEATHER_RAW does not exist". The pipe DDL uses unqualified names, so the session needs `USE SCHEMA TELEMETRY.BRONZE` first.
- `TELEMETRY_LOADER` cannot read `SILVER`, so checks on `STG_WEATHER` run as `TELEMETRY_TRANSFORMER`.

**Decision**
- Marts grain: machine for health, plant + hour for KPIs.
- `temperature_c` test stays at `severity: warn`: weather only exists for some days, so older readings have nulls.
- The cloned pipe stays stopped and the cloned task suspended. The dev clone is a snapshot for CI, not a live copy.

## 2026-12-31 (plan: Thu 31 Dec) - CI, dynamic table and anomaly detection

**Done**
- Added a GitHub Actions workflow that runs `dbt build` against the `TELEMETRY_DEV` clone with key-pair auth. The key comes from a repository secret and is written to a temp file at run time. The workflow is green.
- Pointed the sources at `{{ target.database }}` so CI reads the clone and local runs still read production.
- Filled Bronze with a fast producer run (42,714 readings, 100 machines, max cycle 362). Full `dbt build` passed with 2 intentional warnings.
- Built `machine_latest_state` as a dynamic table with a 1 minute target lag. With the producer running, `MAX(event_time)` advanced on its own with no dbt run in between.
- Built `mart_anomalies`: z-score per sensor against the machine's own baseline (first 30 cycles), flagged above 3 and graded as warning, high or critical (above 3, 5 and 8).

**Hard part**
- The producer replays the dataset in a loop, so every machine repeats its life cycle and values per `cycle` are identical across laps. Drift ordered by `event_time` came out near zero. Ordering by `cycle` fixed it.
- The dynamic table needs change tracking on the Bronze table, and only the table owner can enable it. The first query failed until I did that.
- The first anomaly version flagged 10 machines at cycles 7 to 12, inside their own baseline window. Scoring only from cycle 31 removed 36 false alarms.

**Decision**
- CI runs on a zero-copy clone, never on production.
- Latest state is a dynamic table and not an incremental model, because it refreshes by itself with no scheduler. The cost is the change tracking requirement.
- Thresholds taken from the observed distribution: 7,883 readings above 3, 3,669 above 5, 1,061 above 8. On average the first alert fires at 27% of a machine's life.
- Known limit: a single reading above 3 can still be noise. Requiring a few consecutive cycles would fix it.
