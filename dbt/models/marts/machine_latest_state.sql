{{ config(
    materialized='dynamic_table',
    target_lag='1 minute',
    snowflake_warehouse='TRANSFORM_WH'
) }}

select
    r.machine_id,
    p.plant_name,
    p.city,
    r.cycle,
    r.event_time,
    r.loaded_at,
    r.s2, r.s3, r.s4, r.s7, r.s11, r.s12
from {{ ref('stg_readings') }} r
left join {{ ref('machines') }} m on r.machine_id = m.machine_id
left join {{ ref('plants') }} p on m.plant_id = p.plant_id
qualify row_number() over (partition by r.machine_id order by r.event_time desc) = 1