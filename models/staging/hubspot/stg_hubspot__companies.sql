with source as (
    select * from {{ ref('raw_hubspot__companies') }}
),

industry_mapping as (
    select * from {{ ref('industry_mapping') }}
),

renamed as (
    select
        cast(source.id as {{ dbt.type_int() }}) as company_id,
        trim(source.name) as company_name,
        lower(trim(source.domain)) as company_domain,
        -- sales reps type industry by hand; map every variant to one canonical label
        coalesce(industry_mapping.industry, 'Other') as industry,
        upper(trim(source.country)) as country_code,
        cast(source.numberofemployees as {{ dbt.type_int() }}) as employee_count,
        cast(source.createdate as {{ dbt.type_timestamp() }}) as created_at
    from source
    left join industry_mapping
        on lower(trim(source.industry)) = industry_mapping.raw_value
)

select
    *,
    case
        when employee_count < 20 then '1-19'
        when employee_count < 120 then '20-119'
        else '120+'
    end as company_size_band
from renamed
