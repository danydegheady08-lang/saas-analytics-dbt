-- Link every Stripe customer to a HubSpot company.
-- 1. Use the CRM id stored in Stripe metadata.
-- 2. If it is missing, match the billing email domain to the company website domain.
with customers as (
    select * from {{ ref('stg_stripe__customers') }}
),

companies as (
    select * from {{ ref('stg_hubspot__companies') }}
)

select
    customers.customer_id,
    customers.billing_email,
    customers.created_at,
    coalesce(customers.hubspot_company_id, companies.company_id) as company_id,
    case
        when customers.hubspot_company_id is not null then 'stripe_metadata'
        when companies.company_id is not null then 'email_domain'
        else 'unmatched'
    end as crm_match_method
from customers
left join companies
    on customers.hubspot_company_id is null
    and customers.billing_email_domain = companies.company_domain
