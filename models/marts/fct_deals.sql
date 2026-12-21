-- One row per HubSpot deal with pipeline progress, sales cycle and the company's firmographics.
with deals as (
    select * from {{ ref('stg_hubspot__deals') }}
),

companies as (
    select * from {{ ref('stg_hubspot__companies') }}
),

progress as (
    select * from {{ ref('int_deals__stage_progress') }}
),

stages as (
    select * from {{ ref('deal_stages') }}
)

select
    deals.deal_id,
    deals.company_id,
    companies.company_name,
    companies.industry,
    companies.company_size_band,
    companies.country_code,
    deals.acquisition_source,
    deals.owner_email,
    deals.deal_stage,
    deals.deal_status,
    deals.amount_eur,
    deals.created_at,
    deals.closed_at,
    {{ month_of('deals.created_at') }} as created_month,
    case when deals.deal_status <> 'open'
        then {{ dbt.datediff('cast(deals.created_at as date)', 'cast(deals.closed_at as date)', 'day') }}
    end as sales_cycle_days,
    coalesce(progress.reached_meeting, 0) as reached_meeting,
    coalesce(progress.reached_qualified, 0) as reached_qualified,
    coalesce(progress.reached_demo, 0) as reached_demo,
    coalesce(progress.reached_decision, 0) as reached_decision,
    coalesce(progress.reached_contract, 0) as reached_contract,
    case when deals.deal_status = 'won' then 1 else 0 end as is_won,
    case when deals.deal_status = 'lost' then lost_stage.stage_label end as lost_at_stage
from deals
inner join companies
    on deals.company_id = companies.company_id
left join progress
    on deals.deal_id = progress.deal_id
left join stages as lost_stage
    on progress.last_open_stage_order = lost_stage.stage_order
    and not lost_stage.is_closed
