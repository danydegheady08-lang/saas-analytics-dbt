-- Every month: starting MRR + new + expansion + contraction + churn + reactivation must equal ending MRR.
select
    month_start,
    starting_mrr_eur + new_mrr_eur + expansion_mrr_eur + contraction_mrr_eur
        + churned_mrr_eur + reactivation_mrr_eur as computed_ending_mrr_eur,
    ending_mrr_eur
from {{ ref('metrics_mrr_monthly') }}
where abs(
    starting_mrr_eur + new_mrr_eur + expansion_mrr_eur + contraction_mrr_eur
    + churned_mrr_eur + reactivation_mrr_eur - ending_mrr_eur
) > 0.05
