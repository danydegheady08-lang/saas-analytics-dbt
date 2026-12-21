"""Run every compiled analysis against the local DuckDB warehouse and write the results as Markdown."""
from pathlib import Path
import duckdb

ROOT = Path(__file__).resolve().parent.parent
compiled = sorted((ROOT / "target/compiled/saas_analytics/analyses").glob("*.sql"))
con = duckdb.connect(str(ROOT / "warehouse.duckdb"), read_only=True)
out = []
for path in compiled:
    rel = con.execute(path.read_text())
    cols = [d[0] for d in rel.description]
    rows = rel.fetchall()
    out.append(f"### {path.stem}\n")
    out.append("| " + " | ".join(cols) + " |")
    out.append("|" + "---|" * len(cols))
    for r in rows:
        out.append("| " + " | ".join("" if v is None else (f"{v:,.3f}".rstrip("0").rstrip(".") if isinstance(v, float) else str(v)) for v in r) + " |")
    out.append("")
(ROOT / "analyses/RESULTS.md").write_text("\n".join(out))
print("\n".join(out))
