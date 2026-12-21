{# First day of the month containing the as-of date, as a SQL date literal. #}
{% macro as_of_month() -%}
    date '{{ var("as_of_date")[:7] }}-01'
{%- endmacro %}

{# First day of the month of a date or timestamp expression, returned as a date. #}
{% macro month_of(expr) -%}
    cast({{ dbt.date_trunc('month', expr) }} as date)
{%- endmacro %}

{# Date literal N days before the as-of date (computed in Jinja so it is identical on every warehouse). #}
{% macro as_of_minus_days(days) -%}
    {%- set as_of = modules.datetime.datetime.strptime(var("as_of_date"), "%Y-%m-%d") -%}
    date '{{ (as_of - modules.datetime.timedelta(days=days)).strftime("%Y-%m-%d") }}'
{%- endmacro %}

{# Date expression shifted by N months, always returned as a date. #}
{% macro add_months(expr, n) -%}
    cast({{ dbt.dateadd('month', n, expr) }} as date)
{%- endmacro %}
