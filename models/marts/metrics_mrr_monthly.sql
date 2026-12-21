-- Company-level SaaS metrics per month: MRR waterfall, customers, churn and 12-month retention.
with movements as (
    select * from {{ ref('int_mrr__movements') }}
),

monthly as (
    select
        month_start,
        sum(previous_mrr_eur) as starting_mrr_eur,
        sum(case when mrr_movement = 'new' then mrr_change_eur else 0 end) as new_mrr_eur,
        sum(case when mrr_movement = 'expansion' then mrr_change_eur else 0 end) as expansion_mrr_eur,
        sum(case when mrr_movement = 'contraction' then mrr_change_eur else 0 end) as contraction_mrr_eur,
        sum(case when mrr_movement = 'churn' then mrr_change_eur else 0 end) as churned_mrr_eur,
        sum(case when mrr_movement = 'reactivation' then mrr_change_eur else 0 end) as reactivation_mrr_eur,
        sum(mrr_eur) as ending_mrr_eur,
        sum(case when previous_mrr_eur > 0 then 1 else 0 end) as starting_customers,
        sum(case when mrr_movement = 'new' then 1 else 0 end) as new_customers,
        sum(case when mrr_movement = 'churn' then 1 else 0 end) as churned_customers,
        sum(case when mrr_eur > 0 then 1 else 0 end) as ending_customers
    from movements
    group by month_start
),

-- customers paying 12 months ago, and what the same customers pay today
retention_12m as (
    select
        current_month.month_start,
        count(*) as retention_base_customers_12m,
        sum(current_month.mrr_eur) / nullif(sum(base.mrr_eur), 0) as net_revenue_retention_12m,
        sum(least(current_month.mrr_eur, base.mrr_eur)) / nullif(sum(base.mrr_eur), 0) as gross_revenue_retention_12m
    from movements as base
    inner join movements as current_month
        on base.customer_id = current_month.customer_id
        and current_month.month_start = {{ add_months('base.month_start', 12) }}
    where base.mrr_eur > 0
    group by current_month.month_start
)

select
    monthly.month_start,
    round(monthly.starting_mrr_eur, 2) as starting_mrr_eur,
    round(monthly.new_mrr_eur, 2) as new_mrr_eur,
    round(monthly.expansion_mrr_eur, 2) as expansion_mrr_eur,
    round(monthly.contraction_mrr_eur, 2) as contraction_mrr_eur,
    round(monthly.churned_mrr_eur, 2) as churned_mrr_eur,
    round(monthly.reactivation_mrr_eur, 2) as reactivation_mrr_eur,
    round(monthly.ending_mrr_eur, 2) as ending_mrr_eur,
    round(monthly.ending_mrr_eur * 12, 2) as arr_eur,
    monthly.starting_customers,
    monthly.new_customers,
    monthly.churned_customers,
    monthly.ending_customers,
    round(monthly.ending_mrr_eur / nullif(monthly.ending_customers, 0), 2) as arpa_eur,
    round(1.0 * monthly.churned_customers / nullif(monthly.starting_customers, 0), 4) as logo_churn_rate,
    round(-1.0 * monthly.churned_mrr_eur / nullif(monthly.starting_mrr_eur, 0), 4) as revenue_churn_rate,
    retention_12m.retention_base_customers_12m,
    round(retention_12m.net_revenue_retention_12m, 4) as net_revenue_retention_12m,
    round(retention_12m.gross_revenue_retention_12m, 4) as gross_revenue_retention_12m
from monthly
left join retention_12m
    on monthly.month_start = retention_12m.month_start
