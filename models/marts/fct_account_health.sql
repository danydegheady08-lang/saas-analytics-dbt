-- Current paying customers ranked by churn risk, from the change in product usage.
-- Compares the last 30 days with the 30 days before. A drop this size preceded most churn in the backtest
-- (see analyses/05_usage_drop_churn_backtest.sql).
with accounts as (
    select * from {{ ref('dim_accounts') }}
    where lifecycle_stage = 'customer'
),

events as (
    select
        resolved.company_id,
        events.occurred_on,
        events.user_id
    from {{ ref('stg_app__events') }} as events
    inner join {{ ref('int_app__workspaces_resolved') }} as resolved
        on events.workspace_id = resolved.workspace_id
),

usage_windows as (
    select
        company_id,
        sum(case when occurred_on > {{ as_of_minus_days(30) }} then 1 else 0 end) as events_last_30d,
        sum(case when occurred_on > {{ as_of_minus_days(60) }} and occurred_on <= {{ as_of_minus_days(30) }} then 1 else 0 end) as events_prior_30d
    from events
    where occurred_on > {{ as_of_minus_days(60) }}
    group by company_id
),

scored as (
    select
        accounts.company_id,
        accounts.company_name,
        accounts.industry,
        accounts.owner_email,
        accounts.current_plan_tier,
        accounts.current_mrr_eur,
        accounts.active_users_last_30d,
        accounts.last_active_on,
        coalesce(usage_windows.events_last_30d, 0) as events_last_30d,
        coalesce(usage_windows.events_prior_30d, 0) as events_prior_30d,
        round(
            1.0 * (coalesce(usage_windows.events_last_30d, 0) - usage_windows.events_prior_30d)
            / nullif(usage_windows.events_prior_30d, 0), 4
        ) as usage_change_pct
    from accounts
    left join usage_windows
        on accounts.company_id = usage_windows.company_id
)

select
    *,
    case
        when events_last_30d = 0 then 'at_risk'
        when usage_change_pct <= -0.5 then 'at_risk'
        when usage_change_pct <= -0.25 then 'watch'
        else 'healthy'
    end as health_status
from scored
