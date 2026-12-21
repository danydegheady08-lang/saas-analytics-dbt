"""Draw the README charts from the marts in the local DuckDB warehouse."""
from pathlib import Path
import duckdb
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.ticker as mtick

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets"
OUT.mkdir(exist_ok=True)
con = duckdb.connect(str(ROOT / "warehouse.duckdb"), read_only=True)
from matplotlib.colors import LinearSegmentedColormap
NAVY, INK, MUTED = "#16324f", "#333333", "#6b7785"
COL = {"new": "#16324f", "expansion": "#4a6f94", "reactivation": "#9fb5cb",
       "contraction": "#c3cbd4", "churn": "#7d8894"}
plt.rcParams.update({"font.family": "Liberation Sans", "font.size": 10, "axes.edgecolor": "#c3cbd4",
                     "axes.labelcolor": INK, "xtick.color": MUTED, "ytick.color": MUTED,
                     "axes.spines.top": False, "axes.spines.right": False})

# 1. MRR movements and ending MRR
rows = con.execute("""
    select month_start, new_mrr_eur, expansion_mrr_eur, reactivation_mrr_eur,
           contraction_mrr_eur, churned_mrr_eur, ending_mrr_eur
    from marts.metrics_mrr_monthly order by month_start""").fetchall()
labels = [r[0].strftime("%b %y") for r in rows]
x = range(len(rows))
fig, ax = plt.subplots(figsize=(11, 4.8))
pos = [0] * len(rows)
for i, key in [(1, "new"), (2, "expansion"), (3, "reactivation")]:
    vals = [r[i] for r in rows]
    ax.bar(x, vals, bottom=pos, color=COL[key], label=key.capitalize(), width=0.72)
    pos = [p + v for p, v in zip(pos, vals)]
neg = [0] * len(rows)
for i, key in [(4, "contraction"), (5, "churn")]:
    vals = [r[i] for r in rows]
    ax.bar(x, vals, bottom=neg, color=COL[key], label=key.capitalize(), width=0.72)
    neg = [n + v for n, v in zip(neg, vals)]
ax.axhline(0, color="#9aa5b1", lw=0.8)
ax.set_ylim(min(neg) * 1.2, max(pos) * 1.45)
ax.set_ylabel("MRR movement (EUR)")
ax.yaxis.set_major_locator(mtick.MultipleLocator(2000))
ax.yaxis.set_major_formatter(mtick.FuncFormatter(lambda v, _: f"{v/1000:,.0f}k"))
ax2 = ax.twinx()
ax2.plot(list(x), [r[6] for r in rows], color="#b08d3c", lw=2.2, marker="o", ms=3.5, label="Ending MRR")
ax2.set_ylabel("Ending MRR (EUR)")
ax2.yaxis.set_major_formatter(mtick.FuncFormatter(lambda v, _: f"{v/1000:,.0f}k"))
ax2.spines["right"].set_visible(True)
ax2.set_ylim(0, max(r[6] for r in rows) * 1.15)
ax.set_xticks(list(x))
ax.set_xticklabels(labels, rotation=45, ha="right")
h1, l1 = ax.get_legend_handles_labels()
h2, l2 = ax2.get_legend_handles_labels()
ax.legend(h1 + h2, l1 + l2, loc="upper left", frameon=False, ncol=3)
ax.set_title("MRR waterfall by month", loc="left", fontsize=13, color=NAVY, fontweight="bold")
fig.tight_layout()
fig.savefig(OUT / "mrr_waterfall.png", dpi=160)
plt.close(fig)

# 2. Cohort logo retention heatmap
cells = con.execute("""
    select cohort_month, months_since_first_payment, logo_retention, cohort_customers
    from marts.fct_cohort_retention order by 1, 2""").fetchall()
cohorts = sorted({c[0] for c in cells})
max_m = max(c[1] for c in cells)
grid = [[None] * (max_m + 1) for _ in cohorts]
sizes = {}
for cm, m, r, n in cells:
    grid[cohorts.index(cm)][m] = r
    sizes[cm] = n
fig, ax = plt.subplots(figsize=(11, 6.2))
cmap = LinearSegmentedColormap.from_list("navy", ["#eef2f7", NAVY])
for i, row in enumerate(grid):
    for j, v in enumerate(row):
        if v is None:
            continue
        ax.add_patch(plt.Rectangle((j, i), 0.95, 0.9, color=cmap(v)))
        if j % 2 == 0 or j == len([c for c in row if c is not None]) - 1:
            ax.text(j + 0.47, i + 0.47, f"{v:.0%}", ha="center", va="center", fontsize=6.5,
                    color="white" if v > 0.55 else INK)
ax.set_xlim(0, max_m + 1)
ax.set_ylim(len(cohorts), 0)
ax.set_yticks([i + 0.45 for i in range(len(cohorts))])
ax.set_yticklabels([f"{c.strftime('%b %y')} (n={sizes[c]})" for c in cohorts], fontsize=8)
ax.set_xticks([j + 0.47 for j in range(0, max_m + 1, 2)])
ax.set_xticklabels(range(0, max_m + 1, 2))
ax.set_xlabel("Months since first payment")
ax.set_title("Logo retention by monthly cohort", loc="left", fontsize=13, color=NAVY, fontweight="bold")
for s in ax.spines.values():
    s.set_visible(False)
ax.tick_params(length=0)
fig.tight_layout()
fig.savefig(OUT / "cohort_retention.png", dpi=160)
plt.close(fig)

# 3. Usage drop backtest
res = con.execute(open(ROOT / "target/compiled/saas_analytics/analyses/05_usage_drop_churn_backtest.sql").read()).fetchall()
names = {"0. no usage in the month before": "No usage\nmonth before", "1. usage down 50%+": "Usage down\n50%+",
         "2. usage down 25-50%": "Usage down\n25-50%", "3. stable or growing": "Stable or\ngrowing"}
fig, ax = plt.subplots(figsize=(7.5, 4.2))
colors = ["#c3cbd4", NAVY, "#9fb5cb", "#9fb5cb"]
bars = ax.bar([names[r[0]] for r in res], [r[3] for r in res], color=colors, width=0.6)
for b, r in zip(bars, res):
    ax.text(b.get_x() + b.get_width() / 2, b.get_height() + 0.004, f"{r[3]:.1%}\n({r[2]} of {r[1]:,})",
            ha="center", va="bottom", fontsize=9, color=INK)
ax.yaxis.set_major_locator(mtick.MultipleLocator(0.05))
ax.yaxis.set_major_formatter(mtick.PercentFormatter(1.0, decimals=0))
ax.set_ylim(0, max(r[3] for r in res) * 1.35)
ax.set_ylabel("Churned within 2 months")
ax.set_title("Usage drop vs churn in the next 2 months (backtest)", loc="left", fontsize=12, color=NAVY, fontweight="bold")
fig.tight_layout()
fig.savefig(OUT / "usage_churn_backtest.png", dpi=160)
plt.close(fig)
print("charts written:", sorted(p.name for p in OUT.glob("*.png")))
