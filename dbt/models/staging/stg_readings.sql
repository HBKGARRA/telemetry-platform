with source as (
    select * from {{ source('bronze', 'readings_raw') }}
),

parsed as (
    select
        record_metadata:topic::string || '-' || record_metadata:partition::string
            || '-' || record_metadata:offset::string as reading_id,
        machine_id,
        subset,
        cycle,
        event_time,
        settings:op1::float as op1,
        settings:op2::float as op2,
        settings:op3::float as op3,
        {% for i in range(1, 22) %}
        sensors:s{{ i }}::float as s{{ i }},
        {% endfor %}
        record_metadata:partition::int as kafka_partition,
        record_metadata:offset::number as kafka_offset,
        to_timestamp_ntz(record_metadata:SnowflakeConnectorPushTime::number, 3) as loaded_at
    from source
)

select * from parsed
qualify row_number() over (partition by reading_id order by loaded_at desc) = 1