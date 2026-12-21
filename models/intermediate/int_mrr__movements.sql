-- Classify every customer-month into an MRR movement by comparing it with the month before.
-- Months after a customer churns are kept (with 0 MRR) so churn and reactivation can be detected.
with customer_months as (
    select * from {{ ref('int_mrr__customer_months') }}
),

months as (
    {{ month_spine(var('start_month'), var('as_of_date')[:7] ~ '-01') }}
),

first_month as (
    select customer_id, min(month_start) as first_paid_month
    from customer_months
    group by customer_id
),

grid as (
    select
        first_month.customer_id,
        first_month.first_paid_month,
        months.month_start
    from first_month
    inner join months
        on months.month_start >= first_month.first_paid_month
),

filled as (
    select
        grid.customer_id,
        grid.first_paid_month,
        grid.month_start,
        coalesce(customer_months.mrr_eur, 0) as mrr_eur,
        customer_months.plan_tier,
        customer_months.billing_interval
    from grid
    left join customer_months
        on grid.customer_id = customer_months.customer_id
        and grid.month_start = customer_months.month_start
),

with_previous as (
    select
        *,
        coalesce(lag(mrr_eur) over (partition by customer_id order by month_start), 0) as previous_mrr_eur
    from filled
)

select
    customer_id,
    month_start,
    first_paid_month,
    plan_tier,
    billing_interval,
    previous_mrr_eur,
    mrr_eur,
    mrr_eur - previous_mrr_eur as mrr_change_eur,
    case
        when month_start = first_paid_month then 'new'
        when previous_mrr_eur = 0 and mrr_eur > 0 then 'reactivation'
        when previous_mrr_eur > 0 and mrr_eur = 0 then 'churn'
        when mrr_eur > previous_mrr_eur then 'expansion'
        when mrr_eur < previous_mrr_eur then 'contraction'
        when mrr_eur > 0 then 'retained'
        else 'inactive'
    end as mrr_movement
from with_previous
