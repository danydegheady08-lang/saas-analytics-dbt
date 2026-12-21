-- Product usage per company and calendar month.
with events as (
    select * from {{ ref('stg_app__events') }}
),

workspaces as (
    select * from {{ ref('int_app__workspaces_resolved') }}
)

select
    workspaces.company_id,
    {{ month_of('events.occurred_on') }} as month_start,
    count(*) as events,
    count(distinct events.user_id) as active_users,
    count(distinct events.occurred_on) as active_days,
    sum(case when events.event_name in ('query_run', 'report_created', 'export_csv') then 1 else 0 end) as value_events
from events
inner join workspaces
    on events.workspace_id = workspaces.workspace_id
where workspaces.company_id is not null
group by workspaces.company_id, {{ month_of('events.occurred_on') }}
