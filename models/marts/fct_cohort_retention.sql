-- Logo and revenue retention by first-paid-month cohort.
with movements as (
    select * from {{ ref('int_mrr__movements') }}
),

cohort_base as (
    select
        first_paid_month as cohort_month,
        count(*) as cohort_customers,
        sum(mrr_eur) as cohort_starting_mrr_eur
    from movements
    where month_start = first_paid_month
    group by first_paid_month
),

cohort_months as (
    select
        first_paid_month as cohort_month,
        month_start,
        {{ dbt.datediff('first_paid_month', 'month_start', 'month') }} as months_since_first_payment,
        sum(case when mrr_eur > 0 then 1 else 0 end) as active_customers,
        sum(mrr_eur) as mrr_eur
    from movements
    group by first_paid_month, month_start
)

select
    cohort_months.cohort_month,
    cohort_months.month_start,
    cohort_months.months_since_first_payment,
    cohort_base.cohort_customers,
    cohort_months.active_customers,
    round(cohort_base.cohort_starting_mrr_eur, 2) as cohort_starting_mrr_eur,
    round(cohort_months.mrr_eur, 2) as mrr_eur,
    round(1.0 * cohort_months.active_customers / cohort_base.cohort_customers, 4) as logo_retention,
    round(cohort_months.mrr_eur / nullif(cohort_base.cohort_starting_mrr_eur, 0), 4) as revenue_retention
from cohort_months
inner join cohort_base
    on cohort_months.cohort_month = cohort_base.cohort_month
