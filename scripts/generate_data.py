"""Generate a synthetic, deliberately messy raw dataset for a fictional B2B SaaS company.

Three source systems are simulated, as they would land in a warehouse via an ELT tool:
  * HubSpot  (companies, deals, deal stage history)
  * Stripe   (customers, subscriptions, invoice line items)
  * Product  (workspaces, users, events)

Everything is random but seeded, so the output is reproducible.
No real company or person is represented.
"""
import csv
import math
import random
from datetime import date, datetime, timedelta
from pathlib import Path

random.seed(2026)
OUT = Path(__file__).resolve().parent.parent / "seeds" / "raw"
START = date(2025, 1, 1)
AS_OF = date(2026, 11, 30)

PLANS = {  # plan_id: monthly price in cents
    "starter_monthly": 9900, "growth_monthly": 29900, "scale_monthly": 89900,
    "starter_annual": 99000, "growth_annual": 299000, "scale_annual": 899000,
}
TIERS = ["starter", "growth", "scale"]
INDUSTRIES = {  # canonical -> messy variants as typed by sales reps
    "SaaS": ["SaaS", "saas", " SaaS ", "Software"],
    "Recruitment": ["Recruitment", "recruiting", "Staffing"],
    "Fintech": ["Fintech", "FinTech", "fintech "],
    "Professional Services": ["Professional Services", "Consulting", "professional services"],
    "E-commerce": ["E-commerce", "Ecommerce", "eCommerce"],
}
COUNTRIES = ["DE", "DE", "DE", "AT", "CH", "NL", "GB", "FR", "AE"]
SOURCES = {"ORGANIC_SEARCH": 0.30, "PAID_SEARCH": 0.18, "REFERRALS": 0.48,
           "DIRECT_TRAFFIC": 0.24, "OFFLINE": 0.34}
STAGES = ["appointmentscheduled", "qualifiedtobuy", "presentationscheduled",
          "decisionmakerboughtin", "contractsent"]
OWNERS = ["lena.berg", "omar.haddad", "sofia.marin", "jonas.keller", "maya.osei"]
EVENTS = [("login", 40), ("dashboard_viewed", 25), ("query_run", 18),
          ("report_created", 8), ("export_csv", 6), ("user_invited", 2), ("alert_created", 1)]
NAME_START = ["Nord", "Lum", "Vel", "Tra", "Kin", "Sol", "Bex", "Dal", "Fen", "Rio", "Mar", "Zen", "Cor",
              "Pla", "Hed", "Ova", "Qua", "Ten", "Ulm", "Arc", "Bri", "Cas", "Dro", "Eli", "Fal", "Gra",
              "Hal", "Iso", "Jun", "Kal", "Lio", "Mos", "Nex", "Orb", "Pex", "Rho", "Sto", "Tal", "Vex", "Wen"]
NAME_END = ["beam", "flow", "line", "stack", "works", "base", "point", "grid", "forge", "path", "leaf",
            "wave", "loop", "mint", "port", "scale", "shift", "core", "hive", "nest", "bridge", "field",
            "gate", "harbor", "lane", "peak", "ridge", "spring", "stone", "vale", "yard", "bloom", "crest",
            "dock", "frame", "glow", "hub", "link", "mark", "rise"]
SUFFIX = ["GmbH", "AG", "Labs", "Group", "Partners", "Solutions", "Digital", "Systems"]


def ts(d, hour=None):
    if isinstance(d, date) and not isinstance(d, datetime):
        d = datetime(d.year, d.month, d.day, hour if hour is not None else random.randint(8, 18),
                     random.randint(0, 59), random.randint(0, 59))
    return d.strftime("%Y-%m-%d %H:%M:%S")


def add_months(d, n):
    m = d.month - 1 + n
    y = d.year + m // 12
    return date(y, m % 12 + 1, min(d.day, 28))


def write(name, header, rows):
    with open(OUT / f"{name}.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"{name:40s} {len(rows):>8,d} rows")


def poisson(lam):
    if lam <= 0:
        return 0
    l, k, p = math.exp(-lam), 0, 1.0
    while True:
        k += 1
        p *= random.random()
        if p <= l:
            return k - 1


companies, deals, deal_loads, stage_hist = [], [], [], []
customers, subs, lines, workspaces, users, events = [], [], [], [], [], []
used_names = set()
inv_seq = line_seq = sub_seq = user_seq = ev_seq = 0

span = (AS_OF - START).days
for cid in range(1, 1001):
    # lead volume grows over time: sample created date with an increasing density
    created = START + timedelta(days=int(span * math.sqrt(random.random())) - 45)
    if created < START:
        created = START + timedelta(days=random.randint(0, 30))
    while True:
        name = random.choice(NAME_START) + random.choice(NAME_END)
        if name not in used_names:
            used_names.add(name)
            break
    domain = f"{name.lower()}.{random.choice(['com', 'de', 'io', 'eu'])}"
    canon = random.choice(list(INDUSTRIES))
    employees = int(min(800, max(3, random.lognormvariate(3.3, 1.0))))
    companies.append([cid, f"{name} {random.choice(SUFFIX)}", domain, random.choice(INDUSTRIES[canon]),
                      random.choice(COUNTRIES), employees, ts(created)])

    # ---------------- deal ----------------
    tier = 0 if employees < 20 else 1 if employees < 120 else 2
    if random.random() < 0.2:
        tier = max(0, min(2, tier + random.choice([-1, 1])))
    source = random.choices(list(SOURCES), [30, 22, 14, 20, 14])[0]
    deal_id = 50000 + cid
    deal_created = created + timedelta(days=random.randint(0, 10))
    owner = random.choice(OWNERS)
    p_win = SOURCES[source] * (0.85 if tier == 2 else 1.0)
    won = random.random() < p_win
    cycle = int(random.lognormvariate(3.2 + 0.25 * tier, 0.45))  # days to close
    close = deal_created + timedelta(days=max(5, cycle))
    lost_at = None if won else random.choices(range(5), [30, 25, 20, 15, 10])[0]
    n_stages = 5 if won else lost_at + 1
    stage_dates = [deal_created + timedelta(days=int((close - deal_created).days * i / 5)) for i in range(n_stages)]
    reached = [d for d in stage_dates if d <= AS_OF]
    for st, d in zip(STAGES, reached):
        stage_hist.append([deal_id, st, ts(d)])
    is_closed = close <= AS_OF
    if is_closed:
        stage = "closedwon" if won else "closedlost"
        stage_hist.append([deal_id, stage, ts(close)])
    else:
        stage = STAGES[len(reached) - 1]
    acv = PLANS[f"{TIERS[tier]}_monthly"] * 12 / 100
    amount = "" if (not is_closed and random.random() < 0.15) else f"{acv:.2f}"
    deal_name = f"{companies[-1][1]} - {TIERS[tier].title()}"
    row = [deal_id, cid, deal_name, stage, amount, f"{owner}@cobaltmetrics.io", source,
           ts(deal_created), ts(close) if is_closed else ""]
    deals.append(row)
    # ELT tool re-delivers ~8% of deals (an earlier snapshot), which staging must deduplicate
    if random.random() < 0.08 and len(reached) > 1:
        old = row.copy()
        old[3] = STAGES[len(reached) - 2]
        old[8] = ""
        deal_loads.append(old + [ts(deal_created + timedelta(days=1), 2)])
    deal_loads.append(row + [ts(min(AS_OF, close if is_closed else AS_OF), 3)])

    # ---------------- product trial workspace ----------------
    engagement = random.betavariate(2, 2)
    trial_start = None
    if len(reached) >= 3:
        trial_start = stage_dates[2]
    if trial_start is None:
        continue
    ws_id = f"ws_{cid:05d}"
    workspaces.append([ws_id, "" if random.random() < 0.04 else cid, companies[-1][1], ts(trial_start)])

    # ---------------- subscription lifecycle ----------------
    life = []  # list of (period_start, period_end, plan_id, sub_id)
    churn_date = None
    if won and is_closed:
        cus_id = f"cus_{random.getrandbits(48):012x}"
        meta = "" if random.random() < 0.05 else cid  # some customers created without the HubSpot id
        customers.append([cus_id, f"billing@{domain}", companies[-1][1], meta, ts(close)])
        annual = random.random() < 0.22
        discount_months = 3 if random.random() < 0.12 else 0
        start = close
        churn_p = 0.065 - 0.055 * engagement
        cur_tier = tier
        restarts = 0
        while start <= AS_OF:
            sub_seq += 1
            sub_id = f"sub_{sub_seq:06d}"
            period = start
            n = 0
            ended = None
            status = "active"
            while period <= AS_OF:
                plan = f"{TIERS[cur_tier]}_{'annual' if annual else 'monthly'}"
                end = add_months(period, 12 if annual else 1)
                inv_seq += 1
                inv_id = f"in_{inv_seq:07d}"
                amt = PLANS[plan]
                disc = int(amt * 0.2) if (n < discount_months and not annual) else 0
                inv_status = "paid"
                if end > AS_OF:
                    inv_status = "open" if random.random() < 0.5 else "paid"
                line_seq += 1
                lines.append([f"il_{line_seq:08d}", inv_id, cus_id, sub_id, "subscription", plan,
                              "year" if annual else "month", amt, disc, "eur", period.isoformat(),
                              end.isoformat(), inv_status, ts(period, 1)])
                if n == 0 and restarts == 0 and random.random() < 0.35:  # one-off onboarding fee
                    line_seq += 1
                    lines.append([f"il_{line_seq:08d}", inv_id, cus_id, "", "invoiceitem", "onboarding",
                                  "", 50000, 0, "eur", period.isoformat(), period.isoformat(),
                                  inv_status, ts(period, 1)])
                if random.random() < 0.015:  # duplicate invoice, voided and reissued
                    line_seq += 1
                    lines.append([f"il_{line_seq:08d}", f"in_{inv_seq:07d}v", cus_id, sub_id, "subscription",
                                  plan, "year" if annual else "month", amt, disc, "eur",
                                  period.isoformat(), end.isoformat(), "void", ts(period, 0)])
                n += 1
                period = end
                # what happens at the next renewal
                if annual:
                    if random.random() < 0.14 + 0.1 * (1 - engagement):
                        ended = end
                        break
                    if random.random() < 0.10 and cur_tier < 2:
                        cur_tier += 1
                else:
                    if random.random() < churn_p:
                        ended = end
                        break
                    r = random.random()
                    if r < 0.022 and cur_tier < 2:
                        cur_tier += 1
                    elif r < 0.030 and cur_tier > 0:
                        cur_tier -= 1
            if ended and ended <= AS_OF:
                status = "canceled"
                churn_date = ended
                subs.append([sub_id, cus_id, status, ts(start), ts(ended - timedelta(days=random.randint(3, 25))),
                             ts(ended)])
                life.append((start, ended))
                # ~6% of churned customers come back 2-8 months later
                if restarts == 0 and random.random() < 0.06:
                    restarts += 1
                    start = add_months(ended, random.randint(2, 8))
                    churn_date = None
                    continue
            else:
                subs.append([sub_id, cus_id, "active", ts(start), "", ""])
                life.append((start, AS_OF))
                churn_date = None
            break
    else:
        life.append((trial_start, min(AS_OF, trial_start + timedelta(days=21))))

    # ---------------- users & events ----------------
    n_users = max(1, min(25, math.ceil(employees / 10 * random.uniform(0.5, 1.2))))
    ws_users = []
    for u in range(n_users):
        user_seq += 1
        uid = f"u_{user_seq:06d}"
        joined = trial_start + timedelta(days=random.randint(0, 60) if u else 0)
        ws_users.append((uid, joined))
        users.append([uid, ws_id, f"user{user_seq}@{domain}".upper() if random.random() < 0.1 else f"user{user_seq}@{domain}", ts(joined)])
    if random.random() < 0.15:  # internal support user inside the customer workspace
        user_seq += 1
        uid = f"u_{user_seq:06d}"
        ws_users.append((uid, trial_start))
        users.append([uid, ws_id, f"support{user_seq}@cobaltmetrics.io", ts(trial_start)])
    for a, b in life:
        week = a
        while week < b:
            decay = 1.0
            if churn_date and (churn_date - week).days < 90:
                decay = 0.25 + 0.75 * max(0, (churn_date - week).days) / 90
            for uid, joined in ws_users:
                if joined > week:
                    continue
                for _ in range(poisson(3.0 * engagement * decay)):
                    ev_seq += 1
                    when = datetime(week.year, week.month, week.day) + timedelta(
                        days=random.randint(0, 6), hours=random.randint(7, 21), minutes=random.randint(0, 59))
                    if when.date() > AS_OF:
                        continue
                    name = random.choices([e for e, _ in EVENTS], [w for _, w in EVENTS])[0]
                    events.append([f"ev_{ev_seq:08d}", uid, ws_id, name, when.strftime("%Y-%m-%d %H:%M:%S")])
            week += timedelta(days=7)

write("raw_hubspot__companies", ["id", "name", "domain", "industry", "country", "numberofemployees", "createdate"], companies)
write("raw_hubspot__deals", ["deal_id", "company_id", "dealname", "dealstage", "amount", "hubspot_owner_email",
                             "hs_analytics_source", "createdate", "closedate", "_loaded_at"], deal_loads)
write("raw_hubspot__deal_stage_history", ["deal_id", "dealstage", "entered_at"], stage_hist)
write("raw_stripe__customers", ["id", "email", "name", "metadata_hubspot_company_id", "created"], customers)
write("raw_stripe__subscriptions", ["id", "customer_id", "status", "created", "canceled_at", "ended_at"], subs)
write("raw_stripe__invoice_line_items", ["id", "invoice_id", "customer_id", "subscription_id", "type", "plan_id",
                                         "plan_interval", "amount", "discount_amount", "currency", "period_start",
                                         "period_end", "invoice_status", "invoice_created"], lines)
write("raw_app__workspaces", ["workspace_id", "crm_company_id", "workspace_name", "created_at"], workspaces)
write("raw_app__users", ["user_id", "workspace_id", "email", "created_at"], users)
write("raw_app__events", ["event_id", "user_id", "workspace_id", "event_name", "occurred_at"], events)
