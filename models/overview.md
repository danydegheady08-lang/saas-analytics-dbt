{% docs __overview__ %}
# SaaS revenue analytics

A dbt project that turns raw CRM (HubSpot), billing (Stripe) and product event data from a fictional
B2B SaaS company into tested revenue and retention metrics.

**Layers**

* `staging`: one model per source table. Rename, cast, deduplicate, clean. No business logic.
* `intermediate`: identity resolution across systems and the MRR engine.
* `marts`: what a finance, sales or customer success team queries.

All figures are computed as of `var('as_of_date')` so results are reproducible. All data is synthetic.
{% enddocs %}
