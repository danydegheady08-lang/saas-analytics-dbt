select
    id as customer_id,
    lower(trim(email)) as billing_email,
    {{ dbt.split_part('lower(trim(email))', "'@'", 2) }} as billing_email_domain,
    trim(name) as customer_name,
    cast(metadata_hubspot_company_id as {{ dbt.type_int() }}) as hubspot_company_id,
    cast(created as {{ dbt.type_timestamp() }}) as created_at
from {{ ref('raw_stripe__customers') }}
