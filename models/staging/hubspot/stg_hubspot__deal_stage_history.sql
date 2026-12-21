select
    cast(history.deal_id as {{ dbt.type_int() }}) as deal_id,
    history.dealstage as deal_stage,
    stages.stage_label,
    cast(stages.stage_order as {{ dbt.type_int() }}) as stage_order,
    cast(history.entered_at as {{ dbt.type_timestamp() }}) as entered_at
from {{ ref('raw_hubspot__deal_stage_history') }} as history
inner join {{ ref('deal_stages') }} as stages
    on history.dealstage = stages.deal_stage
