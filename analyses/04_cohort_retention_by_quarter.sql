-- Do newer customers stay longer than older ones? Logo and revenue retention by quarterly cohort.
with cohorts as (
    select * from {{ ref('fct_cohort_retention') }}
),

quarterly as (
    select
        {{ dbt.date_trunc('quarter', 'cohort_month') }} as cohort_quarter,
        months_since_first_payment,
        sum(active_customers) as active_customers,
        sum(cohort_customers) as cohort_customers,
        sum(mrr_eur) as mrr_eur,
        sum(cohort_starting_mrr_eur) as starting_mrr_eur
    from cohorts
    group by 1, 2
)

select
    cast(cohort_quarter as date) as cohort_quarter,
    max(case when months_since_first_payment = 0 then cohort_customers end) as customers,
    round(max(case when months_since_first_payment = 3 then 1.0 * active_customers / cohort_customers end), 3) as logo_m3,
    round(max(case when months_since_first_payment = 6 then 1.0 * active_customers / cohort_customers end), 3) as logo_m6,
    round(max(case when months_since_first_payment = 12 then 1.0 * active_customers / cohort_customers end), 3) as logo_m12,
    round(max(case when months_since_first_payment = 6 then mrr_eur / starting_mrr_eur end), 3) as revenue_m6,
    round(max(case when months_since_first_payment = 12 then mrr_eur / starting_mrr_eur end), 3) as revenue_m12
from quarterly
group by cohort_quarter
order by cohort_quarter
