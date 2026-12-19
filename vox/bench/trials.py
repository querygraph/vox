"""Check answers and pair process-level measurements on Linux and macOS."""
from collections import Counter
import math
import os
import re
import resource
import subprocess
import time

from bench.stats import paired

NATIVE = ("uniform", "skew", "ordered", "reader", "balanced", "hot")
HISTOGRAMS = ("balanced", "hot")


def output(binary, *args):
    return subprocess.run([*binary, *args], check=True, capture_output=True, timeout=180).stdout


def integers(result):
    return [int(line) for line in result.splitlines()]


def arguments(implementation, job, runs, name, files, application):
    args = [str(job), str(runs), files.get(name, "-")]
    if application:
        return (["application"] if implementation == "observed" else []) + args
    mode = "histogram" if name in HISTOGRAMS else name
    return [mode, *args]


def expected_results(binary, files):
    results = {}
    for name in NATIVE:
        if name in HISTOGRAMS:
            counts = Counter(files[name].read_bytes())
            results[name] = [counts[i] for i in range(256)]
        else:
            answer, = integers(output(binary, *arguments("plain", 1, 1, name, files, False)))
            results[name] = [answer]
    return results


def validate(binaries, files, workers, expected):
    """Untimed, including every decoded record, exception order and all bins."""
    reference = files["reader"]
    lines = len(reference.read_bytes().splitlines())
    checks = {}
    for jobs in workers:
        for name, binary in binaries.items():
            external = name not in ("plain", "observed")
            if not external:
                text = output(binary, "validate", str(jobs), reference).decode().strip()
                found = re.fullmatch(r"uniform (\d+) skew (\d+) records (\d+) first_error 5", text)
                if (not found or not all(1 <= int(x) <= jobs for x in found.groups()[:2])
                        or int(found[3]) != lines):
                    raise ValueError(f"{jobs} {name} validation failed: {text}")
                checks[f"{name}-{jobs}"] = text
            for case in HISTOGRAMS if external else NATIVE:
                answer = output(binary, *arguments(name, jobs, 1, case, files, external))
                if integers(answer) != expected[case]:
                    raise ValueError(f"wrong {name} answer at {jobs} on {case}")
            if name == "observed":
                for case in HISTOGRAMS:
                    answer = output(binary, *arguments(name, jobs, 1, case, files, True))
                    if integers(answer) != expected[case]:
                        raise ValueError(f"wrong application answer at {jobs} on {case}")
    return checks


def parse_metrics(log, platform, application):
    def unique(pattern):
        value, = re.findall(pattern, log, re.M)
        return int(value)
    if platform == "Darwin":
        rss = unique(r"^\s*(\d+)\s+maximum resident set size$")
        ins = re.findall(r"^\s*(\d+)\s+instructions retired$", log, re.M)
        instructions = int(ins[0]) if len(ins) == 1 else None
    else:
        rss = 1024 * unique(r"^peak (\d+)$")
        instructions = None
    if rss <= 0 or (instructions is not None and instructions <= 0):
        raise ValueError("invalid resource counters")
    metrics = dict(peakBytes=rss, instructions=instructions)
    if not application:
        (wall, cpu), = re.findall(r"^work ([0-9.]+) ([0-9.]+)$", log, re.M)
        wall, cpu = float(wall), float(cpu)
        if not (0 < wall < math.inf and 0 < cpu < math.inf):
            raise ValueError("invalid native counters")
        metrics.update(seconds=wall, cpu=cpu, effectiveCpus=cpu/wall)
    return metrics


def usage():
    stat = resource.getrusage(resource.RUSAGE_CHILDREN)
    return stat.ru_utime + stat.ru_stime


def measure(platform, command, expected, application):
    timer = ["/usr/bin/time", *(["-l"] if platform == "Darwin" else ["-f", "peak %M"])]
    before = usage()
    start = time.perf_counter()
    p = subprocess.run([*timer, *command], capture_output=True, timeout=180,
                       env=dict(os.environ, LC_ALL="C"))
    wall = time.perf_counter() - start
    cpu = usage() - before
    if p.returncode or integers(p.stdout) != expected:
        raise ValueError(f"failed or wrong answer {command}: {p.stderr[:500]!r}")
    sample = parse_metrics(p.stderr.decode(), platform, application)
    sample.update(processSeconds=wall, processCpu=cpu)
    if application:
        sample.update(seconds=wall, cpu=cpu, effectiveCpus=cpu/wall)
    return sample


def allocation_sample(binary, jobs, case, files, expected):
    mode = "histogram" if case in HISTOGRAMS else case
    p = subprocess.run([*binary, "profile", mode, str(jobs), files.get(case, "-")],
                       check=True, capture_output=True, timeout=180)
    if integers(p.stdout) != expected:
        raise ValueError("wrong allocation trial answer")
    amount, = re.findall(rb"^allocated ([1-9]\d*)$", p.stderr, re.M)
    amount = int(amount)
    if case in HISTOGRAMS:
        # Even ignoring headers, each slice needs 256 native counters.
        slices = (files[case].stat().st_size + 65535) // 65536
        if amount < slices * 256 * 8:
            raise ValueError("missing worker allocations")
    return amount


def summarize(rows, names, rounds):
    data = [[s for s in rows if s["side"] == name and s["round"] > 0] for name in names]
    for side in data:
        if [s["round"] for s in side] != list(range(1, rounds + 1)):
            raise ValueError("missing or misordered measurement")
    result = {}
    for metric in data[0][0]["metrics"]:
        series = [[s["metrics"][metric] for s in side] for side in data]
        if all(x is None for values in series for x in values):
            continue
        if any(x is None for values in series for x in values):
            raise ValueError(f"incomplete series for {metric}")
        result[metric] = paired(*series)
    return result


def experiment(platform, binaries, files, names, jobs, case, runs, rounds, expected):
    application = names[0] != "plain"
    observations = []
    for index in range(rounds + 1):
        for side in names if index % 2 else reversed(names):
            command = [*binaries[side], *arguments(side, jobs, runs, case, files, application)]
            metrics = measure(platform, command, expected[case] * runs, application)
            observations.append(dict(side=side, round=index, metrics=metrics))
    if not application:
        for row in observations:
            row["metrics"]["allocatedBytes"] = allocation_sample(
                binaries[row["side"]], jobs, case, files, expected[case])
    results = summarize(observations, names, rounds)
    wall = results["seconds"]
    print(f"{jobs:2d} {case:10s} {names[0]} {wall['a']['median']:.4f}s "
          f"{names[1]} {wall['b']['median']:.4f}s paired {wall['ratio']:.3f}", flush=True)
    return dict(jobs=jobs, workload=case, a=names[0], b=names[1],
                runs=runs, results=results, samples=observations)
