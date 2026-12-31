# Architecture (v1)

Industrial telemetry platform: NASA C-MAPSS turbofan data replayed as a stream,
plus batch weather data per plant. Medallion architecture in a single Snowflake
database (`TELEMETRY`) with one schema per layer.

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

## Layers
| Layer | Schema | Content | dbt folder |
|---|---|---|---|
| Bronze | `BRONZE` | Raw data as loaded (JSON in VARIANT plus load metadata) | sources |
| Silver | `SILVER` | Cleaned, typed, deduplicated and enriched data | `staging/`, `intermediate/` |
| Gold | `GOLD` | Ready for consumption: machine health, plant KPIs | `marts/` |

## Roles
`SYSADMIN` > `TELEMETRY_ADMIN` > the three working roles.

| Role | Purpose | Access |
|---|---|---|
| `TELEMETRY_ADMIN` | Owns the database and schemas | All |
| `TELEMETRY_LOADER` | Ingestion (connector, Snowpipe) | Writes `BRONZE` |
| `TELEMETRY_TRANSFORMER` | dbt | Reads `BRONZE`, writes `SILVER` and `GOLD` |
| `TELEMETRY_READER` | Consumers (Streamlit, analysts) | Reads `GOLD` only |

## Warehouses
One XSMALL warehouse per workload (`LOADING_WH`, `TRANSFORM_WH`, `ANALYTICS_WH`),
each with a short auto-suspend and its own resource monitor.

## Status
Implemented through the Gold layer: streaming ingestion (Kafka connector with
Snowpipe Streaming), batch weather ingestion (Azure Blob + Snowpipe REST), dbt
models with tests, and a zero-copy dev clone (`TELEMETRY_DEV`). Dynamic Tables,
anomaly alerts and the Streamlit app are next.
