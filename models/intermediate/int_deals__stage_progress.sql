-- How far each deal got through the pipeline.
with history as (
    select * from {{ ref('stg_hubspot__deal_stage_history') }}
)

select
    deal_id,
    max(case when deal_stage = 'appointmentscheduled' then 1 else 0 end) as reached_meeting,
    max(case when deal_stage = 'qualifiedtobuy' then 1 else 0 end) as reached_qualified,
    max(case when deal_stage = 'presentationscheduled' then 1 else 0 end) as reached_demo,
    max(case when deal_stage = 'decisionmakerboughtin' then 1 else 0 end) as reached_decision,
    max(case when deal_stage = 'contractsent' then 1 else 0 end) as reached_contract,
    max(case when deal_stage = 'closedwon' then 1 else 0 end) as is_won,
    max(case when stage_order <= 5 then stage_order end) as last_open_stage_order
from history
group by deal_id
