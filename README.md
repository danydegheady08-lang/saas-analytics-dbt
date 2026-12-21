# SaaS Revenue Analytics with dbt

[![dbt build](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

This dbt project takes raw data from three systems a B2B SaaS company runs on (HubSpot for CRM, Stripe for billing and a product event log) and turns it into tested revenue, retention and churn-risk metrics. The same SQL targets DuckDB (local and CI) and BigQuery.

**Every number below comes from fully synthetic data.** The company ("Cobalt Metrics") is fictional, and so are all the people, accounts and payments in it.

| | |
|---|---|
| Raw data | 9 source tables, about 70,000 rows, deliberately messy |
| Models | 21 (9 staging, 6 intermediate, 6 marts) |
| Tests | 74 data tests, including 2 that reconcile revenue to the cent |
| Business questions | 7 SQL analyses, with results in [`analyses/RESULTS.md`](analyses/RESULTS.md) |
| Warehouses | DuckDB: full build and all tests pass. BigQuery: every model, test and analysis compiles and parses as BigQuery SQL |

## Headline results (as of 30 Nov 2026)

| Metric | Value |
|---|---|
| MRR | €76,245 (ARR €914,944) |
| Paying customers | 261, ARPA €292 |
| Net revenue retention, 12 months | 85.2% (base: 71 customers) |
| Gross revenue retention, 12 months | 67.7% |
| Average monthly logo churn, last 12 months | 2.4% |
| MRR at risk from falling usage | €2,734 across 17 accounts, plus €7,199 on the watch list |

![MRR waterfall](assets/mrr_waterfall.png)

### What the data says

**1. Growth is driven by new logos, not by existing customers.** New MRR averaged about €5,400 a month over the last year. Net revenue retention is 85%, so the existing base shrinks by 15% a year unless sales keeps replacing it. The highest-leverage fix is retention, not more pipeline.

**2. Usage drop is an early warning for churn.** In a backtest over 1,650 paying customer-months, customers whose usage fell by more than half churned within two months 15.6% of the time. Customers with stable or growing usage churned 3.5% of the time, so the at-risk group churned at 4.5 times the rate. That backtest is the basis for [`fct_account_health`](models/marts/fct_account_health.sql), which produces a weekly call list for customer success ([analysis 06](analyses/06_accounts_to_call_this_week.sql)).

![Usage drop backtest](assets/usage_churn_backtest.png)

**3. Referrals close best, organic search pays most.** Referrals win 44.8% of closed deals against 20.5% for paid search. Organic search, however, brings the most current MRR (€29,114). Paid search has the lowest win rate and the least MRR, which makes it the first budget to question.

| Channel | Deals | Win rate | Days to win | Current MRR | Still paying after 6 months |
|---|---|---|---|---|---|
| Organic search | 297 | 35.5% | 31.3 | €29,114 | 89.1% |
| Referrals | 163 | 44.8% | 28.8 | €15,598 | 80.9% |
| Direct traffic | 203 | 26.6% | 30.5 | €13,424 | 92.9% |
| Offline (events) | 129 | 36.2% | 32.6 | €10,009 | 80.8% |
| Paid search | 208 | 20.5% | 30.9 | €8,101 | 87.5% |

**4. Big accounts are slow and hard to win.** Companies with 120 or more employees are won 18.3% of the time after 42.8 days, compared with 33% after 28 to 32 days for smaller companies. They are worth about 2.3 times more than mid-sized accounts, so they still deserve a separate motion.

![Cohort retention](assets/cohort_retention.png)

Early cohorts are small (4 to 14 customers), so their month-12 retention moves a lot with each churn. The cohort table shows the size of every cohort for that reason.

## Lineage

Full model and column documentation: **[browse the dbt docs site](https://danydegheady08-lang.github.io/saas-analytics-dbt/)** (source in [`docs/index.html`](docs/index.html)).


```mermaid
flowchart LR
  subgraph Sources
    H[(HubSpot<br/>companies, deals,<br/>stage history)]
    S[(Stripe<br/>customers, subscriptions,<br/>invoice lines)]
    P[(Product<br/>workspaces, users,<br/>events)]
  end
  subgraph Staging
    sh[stg_hubspot__*]
    ss[stg_stripe__*]
    sp[stg_app__*]
  end
  subgraph Intermediate
    cr[int_stripe__customers_resolved]
    wr[int_app__workspaces_resolved]
    cm[int_mrr__customer_months]
    mv[int_mrr__movements]
    dp[int_deals__stage_progress]
    us[int_product__account_usage_monthly]
  end
  subgraph Marts
    da[dim_accounts]
    fd[fct_deals]
    fm[fct_mrr]
    mm[metrics_mrr_monthly]
    co[fct_cohort_retention]
    ah[fct_account_health]
  end
  H --> sh
  S --> ss
  P --> sp
  sh --> cr & wr & dp & fd
  ss --> cr & cm
  sp --> wr & us
  cm --> mv
  mv --> fm & mm & co & da
  cr --> fm & da
  wr --> us & da
  dp --> fd
  fd --> da & fm
  da --> ah
```

## The hard parts

**Messy raw data, cleaned in staging.**
- The ELT connector re-delivers some HubSpot deals as several snapshots. Staging keeps the latest load per deal.
- Sales reps typed industries by hand ("saas", " SaaS ", "Software", "Staffing"). A reference seed maps every variant to one canonical label.
- Stripe stores amounts in cents with discounts held separately. Staging converts to euros and nets out discounts.
- Voided duplicate invoices and one-off onboarding fees sit next to subscription lines. Neither counts as recurring revenue.
- Our own support staff log in to customer workspaces, and their events are excluded from usage.

**Identity resolution across three systems.** Stripe customers carry the HubSpot id in metadata, except when someone created them by hand. The fallback matches the billing email domain to the company website. Product workspaces work the same way, with exact company name as the fallback. Result: all 319 Stripe customers (18 of them through the email domain) and all 620 workspaces (19 through the name) link to a CRM company. Tests warn if any stay unmatched.

**An MRR engine that can be trusted.**
- Annual plans are spread over 12 months. Monthly plans count in the month their billing period starts.
- MRR is net of discounts, so a discount ending shows up as expansion.
- Paid and open invoices count. Void and uncollectible ones do not.
- Every customer-month is classified as new, expansion, contraction, churn, reactivation or retained.

Two tests guard the engine:
- [`assert_mrr_waterfall_reconciles`](tests/assert_mrr_waterfall_reconciles.sql): starting MRR plus every movement equals ending MRR, every month.
- [`assert_mrr_ties_to_invoices`](tests/assert_mrr_ties_to_invoices.sql): recomputes total MRR straight from invoice lines with a different method and requires a match to the cent.

**One codebase, two warehouses.** Date logic uses dbt's cross-database macros. Generating the month spine uses `adapter.dispatch`, with a DuckDB implementation (`generate_series`) and a BigQuery one (`generate_date_array`). "As of" dates are computed in Jinja, so every warehouse gets the same literal.

## Run it

```bash
pip install -r requirements.txt
export DBT_PROFILES_DIR=.
make all          # dbt build (seeds, 21 models, 74 tests), analyses, charts
```

On BigQuery: `pip install dbt-bigquery`, run `gcloud auth application-default login`, then `GCP_PROJECT=<your-project> dbt build --target bigquery`.

The raw data is generated by [`scripts/generate_data.py`](scripts/generate_data.py) with a fixed seed, so `make data` reproduces it exactly.

## Project layout

```
seeds/raw/          synthetic source tables, as an ELT tool would land them
seeds/reference/    industry mapping, deal stage order
models/staging/     one model per source table
models/intermediate identity resolution, MRR engine, usage rollups
models/marts/       dim_accounts, fct_deals, fct_mrr, metrics_mrr_monthly, fct_cohort_retention, fct_account_health
macros/             month spine (dispatched per warehouse), date helpers, schema naming
tests/              generic tests and reconciliation tests
analyses/           business questions in SQL, results in RESULTS.md
scripts/            data generator, analysis runner, charts
```

## Why I built it

In client work automating CRM follow-ups and monthly board reports, the problems were rarely in the AI part. They were retries creating duplicate rows, records in two systems that didn't match, and figures that had to tie back to the source before anyone would trust them. This project applies the same discipline to revenue data: model it in layers, resolve identities, and test that the numbers reconcile.
