-- How long do deals take to close, and how often are they won, by company size?
select
    company_size_band,
    count(*) as closed_deals,
    sum(is_won) as won,
    round(1.0 * sum(is_won) / count(*), 3) as win_rate,
    round(avg(case when is_won = 1 then sales_cycle_days end), 1) as avg_days_to_win,
    round(avg(case when is_won = 1 then amount_eur end), 0) as avg_won_acv_eur
from {{ ref('fct_deals') }}
where deal_status <> 'open'
group by company_size_band
order by min(case company_size_band when '1-19' then 1 when '20-119' then 2 else 3 end)
