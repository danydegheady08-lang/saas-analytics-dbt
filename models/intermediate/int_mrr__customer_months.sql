-- Monthly recurring revenue per customer and month.
-- Rules:
--   * only recurring subscription lines count (one-off fees are excluded)
--   * paid and open invoices count; void and uncollectible do not
--   * MRR is net of discounts; annual plans are spread evenly over their 12 months
--   * a billing period covers every month from the month it starts up to, not including, the month it ends
with recurring_lines as (
    select
        customer_id,
        plan_tier,
        billing_interval,
        period_start,
        period_end,
        net_amount_eur / case billing_interval when 'year' then 12 else 1 end as monthly_amount_eur
    from {{ ref('stg_stripe__invoice_line_items') }}
    where is_recurring
        and invoice_status in ('paid', 'open')
),

months as (
    {{ month_spine(var('start_month'), var('as_of_date')[:7] ~ '-01') }}
),

expanded as (
    select
        recurring_lines.customer_id,
        months.month_start,
        recurring_lines.plan_tier,
        recurring_lines.billing_interval,
        recurring_lines.monthly_amount_eur
    from recurring_lines
    inner join months
        on months.month_start >= {{ month_of('recurring_lines.period_start') }}
        and months.month_start < {{ month_of('recurring_lines.period_end') }}
)

select
    customer_id,
    month_start,
    sum(monthly_amount_eur) as mrr_eur,
    max(plan_tier) as plan_tier,
    max(billing_interval) as billing_interval,
    count(*) as billing_lines
from expanded
group by customer_id, month_start
