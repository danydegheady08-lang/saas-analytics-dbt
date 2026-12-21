-- Every won deal should have a Stripe customer. A gap means a sale was closed in the CRM but never billed.
{{ config(severity='warn') }}

select deals.deal_id, deals.company_name, deals.closed_at
from {{ ref('fct_deals') }} as deals
left join {{ ref('dim_accounts') }} as accounts
    on deals.company_id = accounts.company_id
where deals.is_won = 1
    and accounts.stripe_customer_id is null
