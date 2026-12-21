{# One row per month (column: month_start) between two dates, inclusive.
   Dispatched so the same models run on DuckDB locally and on BigQuery. #}
{% macro month_spine(start_date, end_date) -%}
    {{ return(adapter.dispatch('month_spine')(start_date, end_date)) }}
{%- endmacro %}

{% macro duckdb__month_spine(start_date, end_date) -%}
    select cast(generate_series as date) as month_start
    from generate_series(date '{{ start_date }}', date '{{ end_date }}', interval 1 month)
{%- endmacro %}

{% macro bigquery__month_spine(start_date, end_date) -%}
    select month_start
    from unnest(generate_date_array(date '{{ start_date }}', date '{{ end_date }}', interval 1 month)) as month_start
{%- endmacro %}

{% macro default__month_spine(start_date, end_date) -%}
    {{ exceptions.raise_compiler_error("month_spine is not implemented for " ~ target.type) }}
{%- endmacro %}
