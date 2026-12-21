-- One row per HubSpot company: a single view across CRM, billing and product.
with companies as (
    select * from {{ ref('stg_hubspot__companies') }}
),

latest_deal as (
    select *
    from (
        select
            *,
            row_number() over (partition by company_id order by created_at desc) as deal_rank
        from {{ ref('fct_deals') }}
    ) as ranked
    where deal_rank = 1
),

customers as (
    select * from {{ ref('int_stripe__customers_resolved') }}
),

mrr as (
    select
        customer_id,
        min(first_paid_month) as first_paid_month,
        max(case when mrr_eur > 0 then month_start end) as last_paid_month,
        sum(case when month_start = {{ as_of_month() }} then mrr_eur else 0 end) as current_mrr_eur,
        max(case when month_start = {{ as_of_month() }} then plan_tier end) as current_plan_tier,
        sum(case when mrr_movement = 'expansion' then 1 else 0 end) as expansion_months
    from {{ ref('int_mrr__movements') }}
    group by customer_id
),

revenue as (
    select
        customer_id,
        sum(net_amount_eur) as lifetime_paid_eur
    from {{ ref('stg_stripe__invoice_line_items') }}
    where invoice_status = 'paid'
    group by customer_id
),

workspaces as (
    select company_id, min(workspace_id) as workspace_id
    from {{ ref('int_app__workspaces_resolved') }}
    where company_id is not null
    group by company_id
),

usage_30d as (
    select
        resolved.company_id,
        count(*) as events_last_30d,
        count(distinct events.user_id) as active_users_last_30d,
        max(events.occurred_on) as last_active_on
    from {{ ref('stg_app__events') }} as events
    inner join {{ ref('int_app__workspaces_resolved') }} as resolved
        on events.workspace_id = resolved.workspace_id
    where events.occurred_on > {{ as_of_minus_days(30) }}
    group by resolved.company_id
)

select
    companies.company_id,
    companies.company_name,
    companies.company_domain,
    companies.industry,
    companies.country_code,
    companies.employee_count,
    companies.company_size_band,
    companies.created_at,
    latest_deal.deal_id as latest_deal_id,
    latest_deal.acquisition_source,
    latest_deal.owner_email,
    latest_deal.deal_status,
    latest_deal.sales_cycle_days,
    customers.customer_id as stripe_customer_id,
    workspaces.workspace_id,
    mrr.first_paid_month,
    mrr.last_paid_month,
    round(coalesce(mrr.current_mrr_eur, 0), 2) as current_mrr_eur,
    mrr.current_plan_tier,
    round(coalesce(revenue.lifetime_paid_eur, 0), 2) as lifetime_paid_eur,
    coalesce(usage_30d.events_last_30d, 0) as events_last_30d,
    coalesce(usage_30d.active_users_last_30d, 0) as active_users_last_30d,
    usage_30d.last_active_on,
    case
        when mrr.current_mrr_eur > 0 then 'customer'
        when mrr.first_paid_month is not null then 'churned'
        when latest_deal.deal_status = 'open' then 'opportunity'
        when latest_deal.deal_status = 'lost' then 'lost'
        else 'lead'
    end as lifecycle_stage
from companies
left join latest_deal
    on companies.company_id = latest_deal.company_id
left join customers
    on companies.company_id = customers.company_id
left join mrr
    on customers.customer_id = mrr.customer_id
left join revenue
    on customers.customer_id = revenue.customer_id
left join workspaces
    on companies.company_id = workspaces.company_id
left join usage_30d
    on companies.company_id = usage_30d.company_id
