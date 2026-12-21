-- One row per paying (or just churned) customer and month, with the MRR movement and account attributes.
with movements as (
    select * from {{ ref('int_mrr__movements') }}
    where mrr_movement <> 'inactive'
),

customers as (
    select * from {{ ref('int_stripe__customers_resolved') }}
),

companies as (
    select * from {{ ref('stg_hubspot__companies') }}
),

deals as (
    select company_id, acquisition_source
    from {{ ref('fct_deals') }}
    where is_won = 1
)

select
    {{ dbt.concat(['movements.customer_id', "'-'", 'cast(movements.month_start as ' ~ dbt.type_string() ~ ')']) }} as customer_month_id,
    movements.customer_id,
    customers.company_id,
    companies.company_name,
    companies.industry,
    companies.company_size_band,
    deals.acquisition_source,
    movements.month_start,
    movements.first_paid_month,
    movements.plan_tier,
    movements.billing_interval,
    round(movements.previous_mrr_eur, 2) as previous_mrr_eur,
    round(movements.mrr_eur, 2) as mrr_eur,
    round(movements.mrr_change_eur, 2) as mrr_change_eur,
    movements.mrr_movement
from movements
inner join customers
    on movements.customer_id = customers.customer_id
left join companies
    on customers.company_id = companies.company_id
left join deals
    on customers.company_id = deals.company_id
