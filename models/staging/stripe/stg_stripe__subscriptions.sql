select
    id as subscription_id,
    customer_id,
    status as subscription_status,
    cast(created as {{ dbt.type_timestamp() }}) as created_at,
    cast(canceled_at as {{ dbt.type_timestamp() }}) as canceled_at,
    cast(ended_at as {{ dbt.type_timestamp() }}) as ended_at
from {{ ref('raw_stripe__subscriptions') }}
