-- Events from our own support staff inside customer workspaces are not customer usage.
with events as (
    select * from {{ ref('raw_app__events') }}
),

users as (
    select * from {{ ref('stg_app__users') }}
)

select
    events.event_id,
    events.user_id,
    events.workspace_id,
    events.event_name,
    cast(events.occurred_at as {{ dbt.type_timestamp() }}) as occurred_at,
    cast(events.occurred_at as date) as occurred_on
from events
inner join users
    on events.user_id = users.user_id
where not users.is_internal
