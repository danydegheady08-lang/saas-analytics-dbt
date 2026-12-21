-- Stripe stores money in cents and discounts separately; convert both to euros.
select
    id as invoice_line_item_id,
    invoice_id,
    customer_id,
    subscription_id,
    type as line_type,
    type = 'subscription' as is_recurring,
    plan_id,
    {{ dbt.split_part('plan_id', "'_'", 1) }} as plan_tier,
    plan_interval as billing_interval,
    cast(amount as {{ dbt.type_numeric() }}) / 100 as gross_amount_eur,
    cast(discount_amount as {{ dbt.type_numeric() }}) / 100 as discount_eur,
    (cast(amount as {{ dbt.type_numeric() }}) - cast(discount_amount as {{ dbt.type_numeric() }})) / 100 as net_amount_eur,
    lower(currency) as currency,
    cast(period_start as date) as period_start,
    cast(period_end as date) as period_end,
    invoice_status,
    cast(invoice_created as {{ dbt.type_timestamp() }}) as invoiced_at
from {{ ref('raw_stripe__invoice_line_items') }}
