select
    user_id,
    workspace_id,
    lower(trim(email)) as email,
    lower(trim(email)) like '%@{{ var("internal_email_domain") }}' as is_internal,
    cast(created_at as {{ dbt.type_timestamp() }}) as created_at
from {{ ref('raw_app__users') }}
