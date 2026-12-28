{{ config(materialized='incremental', unique_key='reading_id') }}

{% set sensors = ['s2', 's3', 's4', 's7', 's11', 's12'] %}

with base as (

    select
        reading_id,
        machine_id,
        cycle,
        event_time,
        loaded_at,
        {% for s in sensors %}
        {{ s }}{{ "," if not loop.last }}
        {% endfor %}
    from {{ ref('stg_readings') }}

    {% if is_incremental() %}
    where event_time >= dateadd('minute', -10, (select max(event_time) from {{ this }}))
    {% endif %}

),

windowed as (

    select
        *,
        {% for s in sensors %}
        avg({{ s }}) over (
            partition by machine_id
            order by event_time
            rows between 4 preceding and current row
        ) as {{ s }}_avg_5,
        {{ s }} - lag({{ s }}) over (
            partition by machine_id
            order by event_time
        ) as {{ s }}_delta{{ "," if not loop.last }}
        {% endfor %}
    from base

)

select * from windowed

{% if is_incremental() %}
where event_time > (select max(event_time) from {{ this }})
{% endif %}