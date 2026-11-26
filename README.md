# Industrial Telemetry Platform on Snowflake

Streaming + batch data platform for monitoring the health of industrial
machines, built on Snowflake, dbt and Kafka with a medallion architecture.

> Status: work in progress (started Nov 2026).

## Problem
<!-- 3-4 lines: what problem this solves and who would use it. -->

## Architecture
<!-- Insert docs/architecture.png once it exists. -->

Medallion layers:

| Layer  | Snowflake schema | dbt folders                 | Purpose                         |
|--------|------------------|-----------------------------|---------------------------------|
| Bronze | BRONZE           | (sources)                   | Raw data exactly as ingested    |
| Silver | SILVER           | staging/, intermediate/     | Cleaned, typed, enriched        |
| Gold   | GOLD             | marts/                      | Business-ready tables and KPIs  |

## Tech stack
Snowflake · dbt · Kafka (Redpanda) · Snowpipe / Snowpipe Streaming ·
Azure Blob Storage · Python · Streamlit in Snowflake · GitHub Actions

## Data sources
- NASA C-MAPSS turbofan degradation dataset, replayed as a live stream
- Open-Meteo weather API (batch)
- Machine-to-plant assignment is a modelling decision (seed data), not real data

## How to run
<!-- Prerequisites, setup, commands. Fill in as the project grows. -->

## Key design decisions
See [docs/decisions](docs/decisions).

## Results
<!-- Filled at the end: rows/day, end-to-end latency, dbt models/tests,
     credits/day. -->

## Limitations and next steps
<!-- Be honest about what is simulated and what you would do in production. -->