"""Check the two comparisons and their control. Render all measurements."""
import json
from statistics import median

from proof_cost import CONTROL, SOURCES, comparisons
from results import ROOT

REPORTS = (
    ("cost", "First comparison", SOURCES),
    ("repeat", "Repeat", SOURCES),
    ("noise", "V7 against itself", CONTROL),
)


def table(data, programs):
    left, right = (side.upper() if side in SOURCES else side.title() for side in programs)
    yield f"| Jobs | Phase | Measure | {left} | {right} | Ratio | Range |"
    yield "| ---: | --- | --- | ---: | ---: | ---: | --- |"
    for jobs, phase, field, a, b, ratios in comparisons(data):
        unit = {"seconds": "Elapsed s", "cpu": "CPU s", "kib": "Peak MiB"}[field]
        divisor = 1024 if field == "kib" else 1
        def summary(values):
            return f"{min(values)/divisor:.2f} / {median(values)/divisor:.2f}"
        yield (f"| {jobs} | {phase} | {unit} | {summary(a)} | {summary(b)} | "
               f"{median(ratios):.3f} | {min(ratios):.3f}–{max(ratios):.3f} |")


def render_proofs():
    lines = [
        "# Cost of the additional proofs",
        "",
        "[Protocol and interpretation](../../VOX_BENCHMARKS.md#v7-proof-cost)",
        "",
        "Each cell gives the minimum and median of six trials. The ratio",
        "is the median of the six right-to-left ratios within the same",
        "round. The range gives their minimum and maximum. Lower is better.",
        "Every trial starts with an empty AnTT cache and checks both kernels.",
        "",
    ]
    host = None
    for suffix, title, programs in REPORTS:
        filename = f"linux-proof-{suffix}.json"
        data = json.loads((ROOT / filename).read_bytes())
        identity = {k: v for k, v in data.items() if k not in ("samples", "models")}
        if host is None:
            host = identity
        if (identity != host or identity["jobs"] != 8 or len(data["samples"]) != 24
                or data["models"] != {k: v[0] for k, v in programs.items()}):
            raise ValueError(f"{filename} has different tools, models, workers or rounds")
        lines += [f"## [{title}](../{ROOT.name}/{filename})", "", *table(data, programs), ""]
    return "\n".join(lines)


if __name__ == "__main__":
    print(render_proofs(), end="")
