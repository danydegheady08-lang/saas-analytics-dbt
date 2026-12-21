-- Backtest: does a drop in product usage predict churn?
-- For every paying customer-month, compare usage with the month before, then check whether the
-- customer churned in the next two months. Months whose outcome is not yet known are excluded.
with mrr as (
    select * from {{ ref('fct_mrr') }}
),

usage as (
    select * from {{ ref('int_product__account_usage_monthly') }}
),

paying_months as (
    select
        mrr.customer_id,
        mrr.company_id,
        mrr.month_start,
        coalesce(this_month.events, 0) as events_this_month,
        coalesce(last_month.events, 0) as events_last_month
    from mrr
    left join usage as this_month
        on mrr.company_id = this_month.company_id
        and mrr.month_start = this_month.month_start
    left join usage as last_month
        on mrr.company_id = last_month.company_id
        and last_month.month_start = {{ add_months('mrr.month_start', -1) }}
    where mrr.mrr_eur > 0
        and mrr.month_start <= {{ add_months(as_of_month(), -2) }}
        and mrr.month_start > mrr.first_paid_month
),

outcomes as (
    select
        paying_months.*,
        case when exists (
            select 1
            from mrr as later
            where later.customer_id = paying_months.customer_id
                and later.mrr_movement = 'churn'
                and later.month_start > paying_months.month_start
                and later.month_start <= {{ add_months('paying_months.month_start', 2) }}
        ) then 1 else 0 end as churned_within_2m
    from paying_months
),

bucketed as (
    select
        *,
        case
            when events_last_month = 0 then '0. no usage in the month before'
            when 1.0 * events_this_month / events_last_month <= 0.5 then '1. usage down 50%+'
            when 1.0 * events_this_month / events_last_month <= 0.75 then '2. usage down 25-50%'
            else '3. stable or growing'
        end as usage_signal
    from outcomes
)

select
    usage_signal,
    count(*) as customer_months,
    sum(churned_within_2m) as churned_within_2m,
    round(1.0 * sum(churned_within_2m) / count(*), 3) as churn_rate_2m
from bucketed
group by usage_signal
order by usage_signal
