-- Independent check of the MRR engine: recompute total MRR straight from invoice lines with a different
-- method (months covered x monthly amount) and compare with the unrounded MRR engine. Must match to the cent.
with lines as (
    select
        net_amount_eur / case billing_interval when 'year' then 12 else 1 end as monthly_amount_eur,
        {{ month_of('period_start') }} as first_month,
        {{ month_of('period_end') }} as end_month
    from {{ ref('stg_stripe__invoice_line_items') }}
    where is_recurring
        and invoice_status in ('paid', 'open')
),

covered as (
    select
        monthly_amount_eur,
        case
            when end_month > {{ as_of_month() }}
                then {{ dbt.datediff('first_month', as_of_month(), 'month') }} + 1
            else {{ dbt.datediff('first_month', 'end_month', 'month') }}
        end as months_covered
    from lines
    where first_month <= {{ as_of_month() }}
),

expected as (
    select sum(monthly_amount_eur * months_covered) as total_eur from covered
),

actual as (
    select sum(mrr_eur) as total_eur from {{ ref('int_mrr__customer_months') }}
)

select expected.total_eur as expected_eur, actual.total_eur as actual_eur
from expected
cross join actual
where abs(expected.total_eur - actual.total_eur) > 0.01
