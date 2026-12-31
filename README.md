# Industrial Telemetry Platform on Snowflake

Streaming + batch data platform for monitoring the health of industrial
machines, built on Snowflake, dbt and Kafka with a medallion architecture.

> Status: work in progress (started Nov 2026).

## Problem
Industrial machines emit sensor readings continuously, but raw readings do not
tell an operator which machine is degrading or how each plant is doing. This
project simulates that case: NASA turbofan telemetry is replayed as a live
stream and combined with hourly weather per plant. The platform ingests both
sources, models them in layers with dbt, and serves machine health and plant
KPIs ready for dashboards and alerts.

## Architecture
```mermaid
flowchart LR
    subgraph Sources
        P[Producer<br/>C-MAPSS replay]
        W[Weather loader<br/>Open-Meteo API]
    end

    subgraph Ingestion
        R[Redpanda<br/>Kafka topic]
        K[Kafka connector<br/>Snowpipe Streaming]
        AZ[Azure Blob<br/>container weather]
        SP[Snowpipe<br/>REST API]
    end

    subgraph Snowflake[Snowflake - database TELEMETRY]
        B[(BRONZE<br/>raw)]
        S[(SILVER<br/>staging and intermediate)]
        G[(GOLD<br/>marts)]
    end

    P --> R --> K --> B
    W --> AZ --> SP --> B
    B -- dbt --> S -- dbt --> G
    G --> ST[Streamlit in Snowflake]
```

Medallion layers:

| Layer  | Snowflake schema | dbt folders                 | Purpose                         |
|--------|------------------|-----------------------------|---------------------------------|
| Bronze | BRONZE           | (sources)                   | Raw data exactly as ingested    |
| Silver | SILVER           | staging/, intermediate/     | Cleaned, typed, enriched        |
| Gold   | GOLD             | marts/                      | Business-ready tables and KPIs  |

## Data lineage
dbt lineage graph: two sources feed the staging models, which converge in
`int_readings_enriched` and end in two marts.

![dbt lineage graph](docs/img/lineage.png)

## Tech stack
Snowflake · dbt · Kafka (Redpanda) · Snowpipe / Snowpipe Streaming ·
Azure Blob Storage · Python · Streamlit in Snowflake · GitHub Actions

## Data sources
- NASA C-MAPSS turbofan degradation dataset, replayed as a live stream
- Open-Meteo weather API (batch)
- Machine-to-plant assignment is a modelling decision (seed data), not real data

## How to run
Prerequisites: Docker Desktop, Python 3.12, a Snowflake account and an Azure
storage account.

1. **Python environment**
   ```bash
   python -m venv .venv
   .venv\Scripts\activate          # Windows
   pip install -r requirements.txt
   copy .env.example .env          # then fill in your own values
   ```
2. **Snowflake objects.** Run the scripts in `infra/snowflake/` in order (01 to
   10) and replace the placeholders (`<YOUR_SAS_TOKEN>`,
   `<PASTE_PUBLIC_KEY_BODY>`, ...) with your own values. Private keys and
   `profiles.yml` live outside the repo.
3. **Dataset.** Download NASA C-MAPSS and put `train_FD001.txt` in
   `data/cmapss/` (the `data/` folder is not versioned).
4. **Kafka stack**
   ```bash
   cd ingestion
   docker compose up -d
   ```
   Put the connector's private key in `ingestion/connect/secrets/` (not
   versioned), then register the sink connector and check its status (use
   `curl.exe` in PowerShell):
   ```bash
   curl -X POST -H "Content-Type: application/json" --data @connect/snowflake-sink.json http://localhost:8083/connectors
   curl http://localhost:8083/connectors/snowflake-telemetry-sink/status
   ```
   The state should be `RUNNING`.
5. **Stream readings**
   ```bash
   python ingestion/producer/producer.py --loop --rate 2
   ```
6. **Load weather**
   ```bash
   python ingestion/weather_loader/weather_loader.py --days 10 --upload
   ```
   Then, as `TELEMETRY_LOADER` with `TELEMETRY.BRONZE` as the current schema:
   `ALTER PIPE WEATHER_PIPE REFRESH;`
7. **Transform**
   ```bash
   cd dbt
   dbt seed
   dbt build
   ```
   `dbt docs generate` and `dbt docs serve` open the documentation and lineage.

Producer unit tests: `pytest ingestion/producer`.

## Key design decisions
Each major choice has its own record in [docs/decisions](docs/decisions).

- **Medallion layers** ([001](docs/decisions/001-medallion.md)). Raw data stays
  untouched in Bronze, so any transformation can be replayed.
- **Two ingestion paths** ([002](docs/decisions/002-streaming.md)). The Kafka
  connector with Snowpipe Streaming loads readings within seconds. Weather
  files go through a Snowpipe triggered by the REST API.
- **Key-pair authentication** for every service user, with no passwords.
  Private keys and `profiles.yml` stay outside the repo.
- **Reading identity.** Each reading is keyed by topic, partition and offset
  (`reading_id`), because `machine_id` plus `cycle` repeats when the producer
  loops over the dataset.
- **Incremental windows.** `int_readings_windows` only processes new rows and
  reads a 10-minute lookback so rolling means and deltas have context.
- **Dev clone and CI.** `TELEMETRY_DEV` is a zero-copy clone used to test
  changes without touching the main database. GitHub Actions runs `dbt build`
  against it on every pull request, with key-pair auth and the key stored as a
  repository secret.
- **Latest state as a Dynamic Table.** `machine_latest_state` keeps the newest
  reading of each machine with a 1 minute target lag, so it refreshes by itself
  with no scheduler. It needs change tracking on the Bronze table.
- **Anomalies against each machine's own baseline.** `mart_anomalies` scores
  every sensor with a z-score against the machine's first 30 cycles and only
  scores later cycles, so a reading is never compared with a baseline that
  contains it. Severity is warning above 3, high above 5 and critical above 8.

## Results
| Metric | Value |
|---|---|
| Sustained ingestion | 2 rows/s (the producer rate), no growing lag. Maximum capacity not measured |
| Kafka to connector lag | median 57 ms, p95 71 ms |
| Age of the newest visible row | 3.5 to 7.0 s |
| Connector paused for about 14 s | 0 rows lost, 0 duplicated |
| dbt project | 8 models, 2 seeds, 42 tests |
| Latest state refresh | Dynamic Table with 1 minute target lag, no dbt run needed |
| Anomaly detector | 7,883 flagged readings, 1,061 of them critical. First alert fires on average at 27% of a machine's life |

Measurement method and caveats are in [docs/metrics.md](docs/metrics.md).

## Limitations and next steps
Limitations:
- The data is simulated. C-MAPSS is replayed as a stream, and the assignment of
  machines to plants and cities is a modelling decision. The weather does not
  affect the engines.
- Weather only exists for the days that were loaded, so older readings have
  null weather and the `temperature_c` test is a warning on purpose.
- Kafka Connect runs on a laptop while the account is in Azure Canada Central,
  so the measured latency includes that distance. The figures come from a
  single short run and are indicative, not a benchmark.
- The weather loader does not call the pipe yet, so new files are loaded with
  `ALTER PIPE ... REFRESH`. Snowpipe auto-ingest was blocked by tenant consent.
- With the producer in loop mode, the first reading of each lap is compared
  against the end of the previous lap.
- The producer replays the dataset in a loop, so each machine lives its life
  cycle several times. Sensor drift is computed by cycle, not by time, to keep
  the laps from mixing.
- The anomaly detector flags single readings. A reading above 3 standard
  deviations can still be noise, so requiring a few consecutive cycles would
  cut false alarms. The 3, 5 and 8 thresholds come from the observed
  distribution and are not tuned against real failures.

Next steps: a Streamlit app in Snowflake on top of the Gold layer, and
persistence rules for the anomaly detector. In production I would also run
Kafka Connect in the same cloud region, add an orchestrator, use a dedicated
CI role limited to the dev database, and keep secrets in a secrets manager.
