with source as (

    select * from {{ source('bronze', 'weather_raw') }}

),

hourly as (

    select
        s.raw:city::string                          as city,
        s.raw:latitude::float                       as latitude,
        s.raw:longitude::float                      as longitude,
        to_timestamp_ntz(replace(t.value::string, 'T', ' '), 'YYYY-MM-DD HH24:MI')
                                                    as observed_at_utc,
        s.raw:hourly:temperature_2m[t.index]::float       as temperature_c,
        s.raw:hourly:relative_humidity_2m[t.index]::float as humidity_pct,
        s.raw:hourly:precipitation[t.index]::float        as precipitation_mm,
        s.raw:hourly:wind_speed_10m[t.index]::float       as wind_speed_kmh,
        s.raw:fetched_at::timestamp_tz              as fetched_at,
        s.source_file,
        s.source_row,
        s.loaded_at
    from source s,
        lateral flatten(input => s.raw:hourly:time) t

)

select *
from hourly
qualify row_number() over (
    partition by city, observed_at_utc
    order by fetched_at desc
) = 1