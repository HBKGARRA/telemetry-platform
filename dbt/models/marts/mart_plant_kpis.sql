{% set sensors = ['s2', 's3', 's4', 's7', 's11', 's12'] %}

select
    plant_id || '-' || to_char(date_trunc('hour', event_time), 'YYYYMMDDHH24') as plant_hour_id,
    plant_id,
    plant_name,
    city,
    date_trunc('hour', event_time) as hour_utc,
    count(*) as readings_count,
    count(distinct machine_id) as active_machines,
    {% for s in sensors %}
    avg({{ s }}) as {{ s }}_avg,
    {% endfor %}
    avg(temperature_c) as temperature_c,
    avg(humidity_pct) as humidity_pct,
    avg(precipitation_mm) as precipitation_mm,
    avg(wind_speed_kmh) as wind_speed_kmh
from {{ ref('int_readings_enriched') }}
group by plant_id, plant_name, city, date_trunc('hour', event_time)