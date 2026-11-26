# 001 — Medallion architecture
- **Context:** The platform ingests raw sensor streams and batch weather data that need to be cleaned, enriched and exposed to analytics with clear ownership per stage.
- **Decision:** Organise data in three layers: Bronze (raw, as ingested), Silver (cleaned, typed, enriched) and Gold (business-ready marts), as schemas BRONZE, SILVER and GOLD in one Snowflake database.
- **Why:** Raw data is kept untouched so any transformation can be replayed, and each layer has a single responsibility, which makes testing and debugging easier.
- **Alternative considered:** The dbt-style naming (raw / staging / marts). It is equivalent, so dbt folders keep their usual names (staging/intermediate = Silver, marts = Gold) and the README documents the mapping.
- **Consequences:** More objects to manage than a single-layer design, but cleaner lineage, easier incremental models and a vocabulary that recruiters from any data stack recognise.