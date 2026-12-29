{% macro rolling_avg(column, partition_by, order_by, n=5) %}
    avg({{ column }}) over (
        partition by {{ partition_by }}
        order by {{ order_by }}
        rows between {{ n - 1 }} preceding and current row
    )
{% endmacro %}