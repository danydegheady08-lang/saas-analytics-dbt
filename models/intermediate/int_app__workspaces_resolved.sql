-- Link every product workspace to a HubSpot company: CRM id first, exact company name as fallback.
with workspaces as (
    select * from {{ ref('stg_app__workspaces') }}
),

companies as (
    select * from {{ ref('stg_hubspot__companies') }}
)

select
    workspaces.workspace_id,
    workspaces.created_at,
    coalesce(workspaces.crm_company_id, companies.company_id) as company_id,
    case
        when workspaces.crm_company_id is not null then 'crm_id'
        when companies.company_id is not null then 'company_name'
        else 'unmatched'
    end as crm_match_method
from workspaces
left join companies
    on workspaces.crm_company_id is null
    and lower(workspaces.workspace_name) = lower(companies.company_name)
