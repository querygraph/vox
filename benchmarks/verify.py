"""Recompute the published 0.1.0 statistics from individual paired trials."""
import json
from pathlib import Path

from bench.runtime import PAIR
from bench.trials import HISTOGRAMS, NATIVE, summarize
from capture import digest
from compare import BACKENDS, PHASES, summary

ROOT = Path(__file__).resolve().parent / "0.1.0"


def read(name, root=ROOT):
    payload = (root / (name + ".json")).read_bytes()
    return json.loads(payload), digest(payload)


def order(rounds, sides):
    # Round zero warms both sides. Subsequent rounds alternate the order.
    return [(i, side) for i in range(rounds + 1)
            for side in (sides if i % 2 else reversed(sides))]


def provers():
    report, _ = read("provers")
    samples = report["samples"]
    keys = [(s["jobs"], s["round"], s["backend"], s["phase"]) for s in samples]
    expected = [(j, i, b, p) for j in report["workers"]
                for i, b in order(report["rounds"], BACKENDS) for p in PHASES]
    if keys != expected or summary(samples, report["workers"]) != report["results"]:
        raise ValueError("prover sample order or summary differs")
    print(f"provers: {len(samples)} samples")


def cells(name, report, expected, runs):
    pending = set(expected)
    total = 0
    for cell in report["comparisons"]:
        sides = cell["a"], cell["b"]
        key = (sides, cell["jobs"], cell["workload"])
        if key not in pending or cell["runs"] != runs:
            raise ValueError(f"{name}: unexpected comparison {key}")
        pending.remove(key)
        samples = cell["samples"]
        if [(s["round"], s["side"]) for s in samples] != order(report["rounds"], sides):
            raise ValueError(f"{name}: wrong trial order for {key}")
        if summarize(samples, sides, report["rounds"]) != cell["results"]:
            raise ValueError(f"{name}: summary differs for {key}")
        total += len(samples)
    if pending:
        raise ValueError(f"{name}: missing comparisons {pending}")
    print(f"{name}: {total} samples")


def application_cases(report, applications):
    return [((a, "observed"), j, w) for j in report["workers"]
            for a in applications for w in HISTOGRAMS]


def native(name, workloads, applications, root=ROOT):
    report, sha = read(name, root)
    expected = [(PAIR, j, w) for j in report["workers"] for w in workloads]
    expected.extend(application_cases(report, applications))
    cells(name, report, expected, report["runs"])
    repeat, repeated = read(name + "-repeat", root)
    if repeat["original"] != sha:
        raise ValueError(f"{name}: repeat refers to a different report")
    cells(name + "-repeat", repeat, outliers(report, repeat["tolerance"]), report["runs"])
    if outliers(repeat, repeat["tolerance"]) or (root / (name + "-noise.json")).is_file():
        noise, _ = read(name + "-noise", root)
        if (noise["original"] != repeated or noise["tolerance"] != repeat["tolerance"]
                or noise["executables"] != dict.fromkeys(PAIR, report["executables"]["observed"])):
            raise ValueError(f"{name}: incorrect identical-command control")
        cells(name + "-noise", noise, outliers(repeat, noise["tolerance"]), report["runs"])
    return report, sha


def outliers(report, threshold):
    return [(PAIR, c["jobs"], c["workload"]) for c in report["comparisons"]
            if (c["a"], c["b"]) == PAIR
            and abs(c["results"]["seconds"]["ratio"] - 1) > threshold]


def traversal():
    previous = tuple(work for work in NATIVE if work != "ordered")
    before, a = native("macos", previous, ["cpp"])
    after, b = native("macos-release", previous, ["cpp"])
    test, _ = read("macos-traversal")
    executables = dict(plain=before["executables"]["observed"],
                       observed=after["executables"]["observed"])
    if test["reports"] != dict(plain=a, observed=b) or test["executables"] != executables:
        raise ValueError("wrong pair of histogram builds")
    if any(before[k] != after[k] for k in ("workers", "inputs", "runs", "harness", "expected")):
        raise ValueError("histogram builds used different experiments")
    cases = [(PAIR, j, w) for j in after["workers"] for w in HISTOGRAMS]
    cells("macos-traversal", test, cases, after["runs"])


def editor():
    import editor_trial
    report, _ = read("editor")
    samples, rounds, edits = report["sessions"], report["rounds"], report["edits"]
    if set(samples) != {"current", "previous"} or min(rounds, edits) < 1:
        raise ValueError("missing editor build or empty experiment")
    if set(report["sources"]) != set(samples) or len(set(report["sources"].values())) != 2:
        raise ValueError("missing or identical editor revisions")
    for name, sessions in samples.items():
        if len(sessions) != rounds + 1:
            raise ValueError(f"{name}: missing editor sessions")
        for session in sessions:
            if any(len(session[k]) != edits for k in ("errors", "fixes")):
                raise ValueError(f"{name}: missing unsaved edits")
            elapsed = (session["startup"] + session["first"] + session["firstFix"]
                       + sum(session["errors"]) + sum(session["fixes"]))
            if session["processSeconds"] < elapsed:
                raise ValueError(f"{name}: overlapping editor measurements")
        if editor_trial.summarize(sessions[1:]) != report["results"][name]:
            raise ValueError(f"{name}: editor summary differs")
    if editor_trial.compare(samples) != report["pairs"]:
        raise ValueError("editor pairing differs")
    print(f"editor: {2 * (rounds + 1)} sessions, {4 * (rounds + 1) * (edits + 1)} diagnostics")


def linux_applications(original, root=ROOT):
    repeat, _ = read("linux-applications", root)
    def setup(report):
        return {k: v for k, v in report.items() if k not in ("rounds", "comparisons")}
    if setup(original) != setup(repeat) or repeat["rounds"] != 2 * original["rounds"]:
        raise ValueError("Linux application repeat requires twice the pairs on the same setup")
    expected = application_cases(original, ("cpp", "rattle"))
    cells("linux-applications", repeat, expected, original["runs"])


def replays(root, source):
    """Compare archived observations within a host and portable fields across hosts."""
    portable = []
    for host in ("macos", "linux"):
        receipt, _ = read(host + "-replay", root)
        one, many = receipt.pop("full")
        package = receipt.pop("standalone")
        if [one["jobs"], many["jobs"], package["jobs"]] != [1, 8, 8]:
            raise ValueError(f"{host}: unexpected replay budgets")
        if one["observations"] != many["observations"]:
            raise ValueError(f"{host}: the two domain budgets disagree")
        for run in (many, package):
            if run["capacity"] < 2 or min(run["pool"][k] for k in ("workers", "calls")) < 1:
                raise ValueError(f"{host}: no parallel replay")
        if receipt["source"] != source or receipt["version"] != root.name:
            raise ValueError(f"{host}: wrong release inputs or version")
        portable.append(receipt)
    if portable[0] != portable[1]:
        raise ValueError("the two release receipts disagree")
    print("replays: macOS and Linux agree on the portable fields")
    return portable[0]


if __name__ == "__main__":
    provers()
    editor()
    replays(ROOT, read("editor")[0]["sources"]["current"])
    traversal()
    mac, _ = native("macos-library", NATIVE, ["cpp"])
    linux, _ = native("linux", NATIVE, ["cpp", "rattle"])
    if linux["executables"]["plain"] != linux["executables"]["observed"]:
        raise ValueError("Linux native executables differ")
    for key in ("sources", "harness", "inputs", "runs", "rounds", "expected", "annotationFlags"):
        if mac[key] != linux[key]:
            raise ValueError(f"the two release builds disagree on {key}")
    linux_applications(linux)
