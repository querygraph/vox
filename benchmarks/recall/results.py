"""Render the V6 trial tables with the same order and rounding on both hosts."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "0.3.0"


def table(comparisons):
    yield "| Jobs | Workload | A ms | B ms | Time | CPU | Ins | RSS MiB | Alloc KiB |"
    yield "| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"
    for cell in comparisons:
        r = cell["results"]

        def times(side):
            stats = r["seconds"][side]
            return f"{1000*stats['min']:.2f} / {1000*stats['median']:.2f}"

        def pair(key, divisor):
            return " / ".join(f"{r[key][s]['median']/divisor:.1f}" for s in ("a", "b"))

        ratios = [f"{r[k]['ratio']:.3f}" if k in r else "—" for k in ("seconds", "cpu", "instructions")]
        columns = [str(cell["jobs"]), cell["workload"], times("a"), times("b"), *ratios,
                   pair("peakBytes", 1024**2), pair("allocatedBytes", 1024)]
        yield "| " + " | ".join(columns) + " |"


def lines(root):
    yield """# Ordered search measurements

The [method](README.md) describes the control builds and data.
Each workload names the ranking, grain and limit. **All** uses the
largest integer as the limit. For the policy tests the grain is
512 and the limit is eight.

- A and B show minimum / median milliseconds for a process's query
  loop, including pool creation and shutdown.
- Time, CPU seconds and retired instructions are median paired B/A
  ratios. Values below one favor B. The Linux VM has no instruction
  count. The instruction count and peak RSS cover the whole process.
- RSS and allocations are medians for A / B. Allocations come from
  a separate, fully sampled pass over one query including pool setup.
  Each trial checks its answer. Every first pair is a warmup.

Regenerate from the Vox root after checking the recordings.

```sh
PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/verify_release.py
python3 -B benchmarks/recall/results.py
```"""
    for host, title in (("macos", "macOS"), ("linux", "Linux")):
        yield f"\n## {title}\n"
        for key, caption, note in (
            ("ranges", "Release and bounded collector", "A is 0.2.0. B is the new collector."),
            ("thin", "Narrow ranges repeated", "Same library pair and executables."),
            ("noise", "Identical commands", "Both commands use the new collector."),
            ("policy", "Policy comparison", "A is the direct predicate. B uses the TypeSec tables."),
            ("policy-repeat", "Longer queries", "Same predicate and tables, longer query loop.")):
            path = root / f"{host}-{key}.json"
            data = json.loads(path.read_bytes())
            yield f"### {caption}\n"
            yield f"{note} [{data['rounds']} pairs](../{root.name}/{path.name}) of {data['runs']} searches.\n"
            yield from table(data["comparisons"])
            yield ""
    yield "## Investigating instruction counts on the Mac\n"
    yield ("At grain two the repeated comparison showed a wide spread. These "
           f"[three runs](../{root.name}/macos-two-rows.json) used the same executables, "
           "24 pairs each and 16 searches per process.")
    tests = json.loads((root / "macos-two-rows.json").read_bytes())["samples"]
    for key, title in [("old", "Both commands use 0.2.0"), ("pair", "0.2.0 and bounded"),
                       ("new", "Both commands use the bounded collector")]:
        yield f"\n### {title}\n"
        yield from table(tests[key]["comparisons"])


def render(root=ROOT):
    return "\n".join(lines(root)) + "\n"


if __name__ == "__main__":
    print(render(), end="")
