{% set sensors = ['s2', 's3', 's4', 's7', 's11', 's12'] %}

with baseline as (
    select
        machine_id,
        {% for s in sensors %}
        avg({{ s }}) as {{ s }}_mean,
        stddev({{ s }}) as {{ s }}_std{{ "," if not loop.last }}
        {% endfor %}
    from {{ ref('int_readings_enriched') }}
    where cycle <= 30
    group by machine_id
),

readings as (
    select *
    from {{ ref('int_readings_enriched') }}
    where cycle > 30
    qualify row_number() over (partition by machine_id, cycle order by event_time desc) = 1
),

scored as (
    select
        r.machine_id,
        r.plant_name,
        r.city,
        r.cycle,
        r.event_time,
        {% for s in sensors %}
        (r.{{ s }} - b.{{ s }}_mean) / nullif(b.{{ s }}_std, 0) as {{ s }}_z{{ "," if not loop.last }}
        {% endfor %}
    from readings r
    join baseline b on r.machine_id = b.machine_id
),

flagged as (
    select
        *,
        greatest({% for s in sensors %}abs({{ s }}_z){{ "," if not loop.last }}{% endfor %}) as max_abs_z
    from scored
)

select
    *,
    case
        when max_abs_z > 8 then 'critical'
        when max_abs_z > 5 then 'high'
        else 'warning'
    end as severity
from flagged
where max_abs_z > 3
