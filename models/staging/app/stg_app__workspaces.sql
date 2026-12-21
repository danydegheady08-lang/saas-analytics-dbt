select
    workspace_id,
    cast(crm_company_id as {{ dbt.type_int() }}) as crm_company_id,
    trim(workspace_name) as workspace_name,
    cast(created_at as {{ dbt.type_timestamp() }}) as created_at
from {{ ref('raw_app__workspaces') }}
