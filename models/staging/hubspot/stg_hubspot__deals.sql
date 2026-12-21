-- The ELT connector re-delivers some deals as several snapshots.
-- Keep only the most recent load of each deal.
with source as (
    select * from {{ ref('raw_hubspot__deals') }}
),

ranked as (
    select
        *,
        row_number() over (partition by deal_id order by _loaded_at desc) as load_rank
    from source
)

select
    cast(deal_id as {{ dbt.type_int() }}) as deal_id,
    cast(company_id as {{ dbt.type_int() }}) as company_id,
    trim(dealname) as deal_name,
    dealstage as deal_stage,
    case dealstage
        when 'closedwon' then 'won'
        when 'closedlost' then 'lost'
        else 'open'
    end as deal_status,
    cast(amount as {{ dbt.type_numeric() }}) as amount_eur,
    lower(hubspot_owner_email) as owner_email,
    lower(hs_analytics_source) as acquisition_source,
    cast(createdate as {{ dbt.type_timestamp() }}) as created_at,
    cast(closedate as {{ dbt.type_timestamp() }}) as closed_at,
    cast(_loaded_at as {{ dbt.type_timestamp() }}) as loaded_at
from ranked
where load_rank = 1
