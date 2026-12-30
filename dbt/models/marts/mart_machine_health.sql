{% set sensors = ['s2', 's3', 's4', 's7', 's11', 's12'] %}

select
-- identity
machine_id,
plant_id,
plant_name,
city,
-- activity
count(*) as readings_count,
min(event_time) as first_reading_at,
max(event_time) as last_reading_at,
max(cycle) as max_cycle,
--sensors median and derv
{% for s in sensors %}
avg({{ s }}) as {{ s }}_avg,
max_by({{ s }}, event_time) - min_by({{ s }}, event_time) as {{ s }}_drift{{ "," if not loop.last }}
{% endfor %}

from {{ ref('int_readings_enriched') }}
group by machine_id, plant_id, plant_name, city