# Data

## Source dataset
NASA C-MAPSS turbofan engine degradation simulation (NASA Prognostics Data
Repository; Saxena & Goebel, 2008). It is **simulated** data, not real aircraft.
Each engine starts healthy and degrades flight after flight until it fails.

- Files used: `train_FD001.txt` (100 engines run to failure, ~20.6k rows).
  `test_*` and `RUL_*` files are for building predictive models and are not used.
- One row = one flight (cycle) of one engine: engine id, cycle, 3 operating
  settings and 21 sensor readings. Files are whitespace-separated, no header.
- The four subsets (FD001-FD004) are independent simulations with different
  operating conditions and fault modes. Engine numbers repeat across subsets.

## Event schema (message sent to Kafka)
One event = one row of the dataset, sent as JSON.

| Field | Type | Description |
|---|---|---|
| machine_id | string | Unique engine id across subsets, e.g. `FD001-0042` |
| subset | string | Source simulation, e.g. `FD001` |
| cycle | integer | Flight number since the engine was new (1 to failure) |
| event_time | timestamp (UTC, ISO 8601) | Time the producer emits the event. Not in the dataset: generated, so end-to-end latency can be measured |
| settings | object | `op1`, `op2`, `op3` (floats): operating conditions of that flight |
| sensors | object | `s1` to `s21` (floats): sensor readings of that flight |

## Notes
- Remaining useful life (RUL) is not part of the event. It is not known in a real
  system; it is derived later in dbt (last cycle of the engine minus current cycle).
- Plant and location of each machine are not in the event. They come from a seed
  table in dbt (machine-to-plant assignment is a modelling decision).

## Plants and machine assignment (seeds)

The C-MAPSS dataset contains no information about where each engine is located, so
the link between engines and plants is a **modeling decision, not real data**.

- `dbt/seeds/plants.csv`: 5 plants, one per city (Madrid, Barcelona, Sevilla, Valencia,
  Bilbao), with the coordinates used to request weather from Open-Meteo. The `city`
  column matches the `city=` partition of the weather files, so both can be joined directly.
- `dbt/seeds/machines.csv`: the 100 engines of subset FD001 (`FD001-0001` to `FD001-0100`),
  assigned to plants in contiguous blocks of 20 (engines 1-20 to P01, 21-40 to P02, and
  so on). The `machine_id` has the same format as in the streamed events.

Consequence: the weather data is used as context (enrichment) for each plant. Because the
engines are simulated and their location is arbitrary, any relationship between weather
and engine degradation in this project is illustrative, not causal.