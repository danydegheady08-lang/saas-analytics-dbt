-- Which acquisition channel brings the best customers, not just the most deals?
with deals as (
    select * from {{ ref('fct_deals') }}
),

mrr as (
    select * from {{ ref('fct_mrr') }}
),

-- customers who started at least 6 months before the as-of month, and whether they still paid 6 months later
six_month_retention as (
    select
        start_month.acquisition_source,
        count(*) as customers_eligible,
        sum(case when later.mrr_eur > 0 then 1 else 0 end) as still_paying_after_6m
    from mrr as start_month
    left join mrr as later
        on start_month.customer_id = later.customer_id
        and later.month_start = {{ add_months('start_month.month_start', 6) }}
    where start_month.mrr_movement = 'new'
        and start_month.month_start <= {{ add_months(as_of_month(), -6) }}
    group by start_month.acquisition_source
),

current_mrr as (
    select acquisition_source, sum(mrr_eur) as current_mrr_eur, count(*) as paying_customers
    from mrr
    where month_start = {{ as_of_month() }}
        and mrr_eur > 0
    group by acquisition_source
)

select
    deals.acquisition_source,
    count(*) as deals_created,
    sum(deals.is_won) as deals_won,
    round(1.0 * sum(deals.is_won) / nullif(sum(case when deals.deal_status <> 'open' then 1 else 0 end), 0), 3) as win_rate,
    round(avg(case when deals.is_won = 1 then deals.sales_cycle_days end), 1) as avg_days_to_win,
    current_mrr.paying_customers,
    round(current_mrr.current_mrr_eur, 0) as current_mrr_eur,
    round(1.0 * six_month_retention.still_paying_after_6m / nullif(six_month_retention.customers_eligible, 0), 3) as retention_6m
from deals
left join current_mrr
    on deals.acquisition_source = current_mrr.acquisition_source
left join six_month_retention
    on deals.acquisition_source = six_month_retention.acquisition_source
group by
    deals.acquisition_source,
    current_mrr.paying_customers,
    current_mrr.current_mrr_eur,
    six_month_retention.still_paying_after_6m,
    six_month_retention.customers_eligible
order by current_mrr_eur desc
