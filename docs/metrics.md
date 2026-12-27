## Resultados

| Métrica | Valor |
|---|---|
| Filas por segundo (sostenido) | 2,0, igual al ritmo del producer; el conector no acumula retraso. No se ha medido el techo de capacidad |
| Retraso Kafka -> conector | mediana 57 ms, p95 71 ms (máx. 1,2 s, pico aislado) |
| Antigüedad de la última fila visible | media 5,6 s, rango 3,5-7,0 s (n=11) |
| Pausa del conector (~14 s) | 0 filas perdidas, 0 duplicadas (720 filas = 720 offsets distintos = 720 esperados) |
| Recuperación tras# Streaming metrics

First measurements of the Kafka to Snowflake streaming path.

- **Date:** 2026-12-27
- **Path:** producer (Python) -> Redpanda -> Kafka Connect -> `BRONZE.READINGS_RAW`
- **Connector:** Snowflake Kafka connector v4.5.0 (Snowpipe Streaming)
- **Environment:** Redpanda and Kafka Connect in Docker on a laptop; Snowflake
  account on Azure Canada Central
- **Load:** producer at 2 messages/s, about 5 minutes, 507 new messages
  (720 rows in the table including 213 from an earlier test)

## Results

| Metric | Value |
|---|---|
| Sustained throughput | 2.0 rows/s, equal to the producer rate; the connector keeps up with no growing lag. Maximum capacity was not measured |
| Kafka -> connector lag | median 57 ms, p95 71 ms (max 1.2 s, isolated spike) |
| Age of the newest visible row | mean 5.6 s, range 3.5-7.0 s (n = 11) |
| Connector paused for about 14 s | 0 rows lost, 0 duplicated (720 rows = 720 distinct offsets = 720 expected) |
| Recovery after resume | the backlog drained within seconds; held-back rows waited up to 14.4 s |

## What this shows

- Delivery is reliable: pausing and resuming the connector under load lost and
  duplicated nothing.
- Almost all of the end-to-end latency (about 4-7 s) happens after the connector
  pushes the data, while Snowflake makes it queryable. The Kafka side adds only
  tens of milliseconds. This is consistent with the 5-10 s range Snowflake
  documents for this architecture; the exact internal mechanism was not verified.

## How it was measured

All queries are in `scripts/metrics.sql`.

1. Start the stack with `docker compose up -d` and check that the connector is
   `RUNNING` through the Kafka Connect REST API.
2. Run the producer (`python ingestion/producer/producer.py --loop`) for about
   5 minutes and sample query 2 about 10 times.
3. With the producer still running, pause and resume the connector:
   `PUT /connectors/snowflake-telemetry-sink/pause` and `/resume`.
4. Stop the producer, wait about 30 seconds and run queries 1 and 3.

## Limitations

- Kafka Connect runs on a laptop, not in the same Azure region as the account,
  so the measured latency includes that distance.
- The age of the newest row compares the laptop clock (`event_time`) with the
  Snowflake clock, so it carries a small clock-skew error.
- Few samples and a single run: these are indicative figures, not a benchmark.
- The producer ran at a realistic rate of 2 messages/s; the connector's maximum
  throughput was not tested. reanudar | el atraso acumulado se vació en pocos segundos; máx. 14,4 s de espera para las filas retenidas |