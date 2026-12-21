-- How fast is recurring revenue growing, and is the growth healthy?
select
    month_start,
    ending_mrr_eur,
    ending_mrr_eur - starting_mrr_eur as net_new_mrr_eur,
    new_mrr_eur,
    expansion_mrr_eur,
    churned_mrr_eur,
    ending_customers,
    arpa_eur,
    logo_churn_rate,
    retention_base_customers_12m,
    net_revenue_retention_12m,
    gross_revenue_retention_12m
from {{ ref('metrics_mrr_monthly') }}
where month_start > {{ add_months(as_of_month(), -12) }}
order by month_start
