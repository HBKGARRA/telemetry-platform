select
    r.*,
    m.plant_id,
    p.plant_name,
    p.city,
    w.temperature_c,
    w.humidity_pct,
    w.precipitation_mm,
    w.wind_speed_kmh
from {{ ref('int_readings_windows') }} r
left join {{ ref('machines') }} m
    on r.machine_id = m.machine_id
left join {{ ref('plants') }} p
    on m.plant_id = p.plant_id
left join {{ ref('stg_weather') }} w
    on w.city = p.city
   and w.observed_at_utc = date_trunc('hour', r.event_time)