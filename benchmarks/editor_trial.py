"""Measure a new editor session, then repeated unsaved edits and corrections."""
import argparse
import os
from pathlib import Path
from statistics import median
import subprocess
import tempfile
from time import perf_counter

from bench.stats import paired
from bench.systems import machine
from bench.trials import parse_metrics, usage
from capture import OUT, digest, fingerprint, identity, inputs, publish
from contracts import CONTRACTS
import examples
import lsp


def exchange(process, method, **fields):
    lsp.write(process.stdin, method=method, **fields)
    reply = lsp.read(process.stdout)
    if not reply:
        raise ValueError("editor server stopped")
    return reply


def check_error(items, changed):
    item, = items
    a, b = (item["range"][key] for key in ("start", "end"))
    line = changed.splitlines()[a["line"]]
    data = item["data"]
    # ASCII before the edit, so UTF-16 indices are also string indices.
    if (item["code"] != "V101" or a["line"] != b["line"]
            or line[a["character"]:b["character"]] != "n + grain"
            or data["operation"] != "add" or data["expected"] != 1
            or data["inputs"] != {"n": 2, "grain": str(2**62-1)}):
        raise ValueError("wrong counterexample or source range")


def session(root, clean, broken, edits, system):
    uri = (root / "lib/parallel.ml").as_uri()
    timer = ["/usr/bin/time", *(["-l"] if system == "Darwin" else ["-f", "peak %M"])]
    with tempfile.TemporaryDirectory() as cache, tempfile.TemporaryFile() as log:
        # No past verdict or compiled editor workspace can help the first open.
        env = dict(os.environ, VOX_OUT=cache, LC_ALL="C")
        cpu = usage()
        start = perf_counter()
        with subprocess.Popen([*timer, "aurox/vox", "lsp"], env=env, cwd=root,
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log) as server:
            init = exchange(server, "initialize", id=1, params={})
            if init["result"]["capabilities"]["positionEncoding"] != "utf-16":
                raise ValueError("unexpected position encoding")
            lsp.write(server.stdin, method="initialized", params={})
            times = dict(startup=perf_counter() - start, errors=[], fixes=[])
            for version in range(1, 2 * edits + 3):
                doc = dict(uri=uri, version=version)
                text = broken if version % 2 else clean
                if version == 1:
                    method = "textDocument/didOpen"
                    params = dict(textDocument=dict(doc, text=text, languageId="ocaml"))
                else:
                    method = "textDocument/didChange"
                    params = dict(textDocument=doc, contentChanges=[dict(text=text)])
                sent = perf_counter()
                reply = exchange(server, method, params=params)
                elapsed = perf_counter() - sent
                answer = reply["params"]
                if (reply["method"] != "textDocument/publishDiagnostics"
                        or any(answer[k] != v for k, v in doc.items())):
                    raise ValueError("unrelated or stale diagnostic")
                if version % 2:
                    check_error(answer["diagnostics"], broken)
                elif answer["diagnostics"]:
                    raise ValueError("repair did not clear the error")
                if version == 1:
                    times["first"] = elapsed
                elif version == 2:
                    times["firstFix"] = elapsed
                else:
                    times["errors" if version % 2 else "fixes"].append(elapsed)
            if exchange(server, "shutdown", id=2)["result"] is not None:
                raise ValueError("unexpected shutdown reply")
            lsp.write(server.stdin, method="exit")
            if server.wait(timeout=10) != 0:
                raise ValueError("editor server failed")
        times.update(processSeconds=perf_counter()-start, processCpu=usage()-cpu)
        log.seek(0)
        times.update(parse_metrics(log.read().decode(), system, True))
    return times


def inventory():
    paths = [Path("vox/check.antt.in")]
    groups = {}
    for name in ("pool", "reader", "histogram", "ordered", "applications"):
        contract = CONTRACTS[name]
        files = [f"vox/proofs/{part}.antt" for part in contract.fragments]
        groups[name] = dict(claims=len(contract.claims), assumptions=list(contract.assumptions),
                            fragments=files)
    paths.extend(map(Path, groups["applications"]["fragments"]))
    paths.extend([Path("vox/contracts.json"), Path("aurox/vox.json")])
    return dict(lines={str(f): len(f.read_bytes().splitlines()) for f in paths}, groups=groups)


def summarize(samples):
    columns = {}
    for key, first in samples[0].items():
        values = ([n for sample in samples for n in sample[key]] if isinstance(first, list)
                  else [sample[key] for sample in samples])
        if any(v is not None for v in values):
            columns[key] = dict(count=len(values), minimum=min(values),
                                median=median(values), maximum=max(values))
    return columns


def compare(samples):
    # Pair sessions, giving each session the same weight for each metric.
    def value(item):
        return median(item) if isinstance(item, list) else item
    results = {}
    for key in samples["current"][0]:
        series = [[value(row[key]) for row in samples[side][1:]]
                  for side in ("previous", "current")]
        if not all(v is None for side in series for v in side):
            results[key] = paired(*series)
    return results


def revision(root):
    # Both directories use the current input list and identical native library.
    paths = inputs().keys()
    return identity(fingerprint({p: (root / p).read_bytes() for p in paths}))


def measure(rounds, edits, previous):
    if min(rounds, edits) < 1:
        raise ValueError("positive session and edit counts required")
    host = machine()
    source = Path("lib/parallel.ml")
    clean = source.read_text()
    broken = examples.apply(source, clean, "overflow")
    roots = {"current": Path.cwd()}
    if previous:
        roots["previous"] = previous.resolve()
        if (roots["previous"] / source).read_text() != clean:
            raise ValueError("the scheduler input changed")
    before = {side: revision(path) for side, path in roots.items()}
    sessions = {side: [] for side in roots}
    for i in range(rounds + 1):
        for side in roots if i % 2 == 0 else reversed(roots):
            sample = session(roots[side], clean, broken, edits, host["system"])
            sessions[side].append(sample)
            print(i, side, "open", round(sample["first"], 3),
                  "edit", round(median(sample["errors"]), 3), flush=True)
    if before != {side: revision(path) for side, path in roots.items()}:
        raise ValueError("editor inputs changed while measuring")
    result = {k: summarize(trials[1:]) for k, trials in sessions.items()}
    target = OUT / "editor-times.json"
    target.parent.mkdir(exist_ok=True, parents=True)
    publish(target, dict(host=host, sources=before, inventory=inventory(), rounds=rounds,
                         edits=edits, edit=digest(broken.encode()), sessions=sessions,
                         results=result, pairs=compare(sessions) if previous else {}))
    print(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sessions", type=int, default=6)
    parser.add_argument("--edits", type=int, default=6)
    parser.add_argument("--previous", type=Path, help="also run this trusted checkout's editor")
    args = parser.parse_args()
    measure(args.sessions, args.edits, args.previous)
