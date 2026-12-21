-- The latest month's MRR must equal the sum of current MRR across all accounts.
-- dim_accounts rounds each account to the cent, so the sum may drift by at most half a cent per account.
with metrics as (
    select ending_mrr_eur
    from {{ ref('metrics_mrr_monthly') }}
    where month_start = {{ as_of_month() }}
),

accounts as (
    select
        sum(current_mrr_eur) as total_current_mrr_eur,
        sum(case when current_mrr_eur > 0 then 1 else 0 end) as paying_accounts
    from {{ ref('dim_accounts') }}
)

select *
from metrics
cross join accounts
where abs(metrics.ending_mrr_eur - accounts.total_current_mrr_eur) > 0.005 * (accounts.paying_accounts + 1)
