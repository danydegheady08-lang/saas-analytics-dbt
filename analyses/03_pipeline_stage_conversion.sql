-- Where do deals leak out of the pipeline? Only deals created 90+ days before the as-of date,
-- so recent deals that are still open do not drag conversion down.
with deals as (
    select * from {{ ref('fct_deals') }}
    where cast(created_at as date) <= {{ as_of_minus_days(90) }}
)

select 'Meeting booked' as stage, 1 as stage_order, sum(reached_meeting) as deals from deals
union all select 'Qualified', 2, sum(reached_qualified) from deals
union all select 'Demo', 3, sum(reached_demo) from deals
union all select 'Decision maker bought in', 4, sum(reached_decision) from deals
union all select 'Contract sent', 5, sum(reached_contract) from deals
union all select 'Closed won', 6, sum(is_won) from deals
order by stage_order
