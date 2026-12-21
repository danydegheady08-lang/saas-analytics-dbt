-- The ten at-risk accounts with the most MRR: the customer success call list.
select
    company_name,
    industry,
    current_plan_tier,
    current_mrr_eur,
    events_prior_30d,
    events_last_30d,
    usage_change_pct,
    last_active_on,
    owner_email
from {{ ref('fct_account_health') }}
where health_status = 'at_risk'
order by current_mrr_eur desc, usage_change_pct
limit 10
