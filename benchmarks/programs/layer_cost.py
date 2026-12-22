"""Time a project in layers: a first build, a private edit and a changed rule."""
import argparse
import json
from pathlib import Path
import tempfile

import capture
from bench import systems, trials
from check_cost import timed

HERE = Path("examples/checkout")
FILES = ["price.ml", "cart.ml", "checkout.ml", "receipt.ml"]
SIDES = ("one", "four", "repeat", "private", "rule")


def edited(price, side, i):
    """New bytes each time. The private edit keeps the rule, the other one changes it."""
    if side == "private":
        return price.replace("quantity >= 10", f"quantity >= {11 + i}")
    if side == "rule":
        return price.replace("quantity * 50", f"quantity * {49 - i}").replace("quantity * 45", f"quantity * {48 - i}")
    return price


def audit(report, side):
    built, recompiled = report["built"], report["recompiled"]
    expected = dict(one=(FILES, []), four=(FILES, []), repeat=([], []),
                    private=(FILES, FILES[1:]), rule=(FILES, []))[side]
    if (built, recompiled) != expected:
        raise ValueError(f"{side} built {built} and recompiled {recompiled}")
    store = Path(report["directory"]).parent.parent
    records = {}
    for file, entry in report["modules"].items():
        proof = json.loads((store / entry["key"] / "proof/result.json").read_bytes())
        if proof["kernels"] != ["new", "proved"] or proof["axioms"]:
            raise ValueError(f"incomplete proof of {file}")
        records[file] = {name: proof[name] for name in ("claims", "statements", "offers", "relies",
                                                       "driver", "rattle", "binaries") if name in proof}
    return records


def collect(root, rounds):
    machine = systems.machine()
    host = machine["system"]
    command = Path("aurox/vox").resolve()
    driver = capture.inputs()
    folder, active = root / "checkout", root / "active"
    folder.mkdir()
    for name in (*FILES, *(file + "i" for file in FILES), "vox.project.json"):
        (folder / name).write_bytes((HERE / name).read_bytes())
    price = (folder / "price.ml").read_text()
    _, seed = timed(host, command, ["build", folder, "--out", active, "-j", "4"])
    reference = audit(seed, "four")
    observations = []
    for i in range(rounds):
        for side in (reversed(SIDES) if i % 2 else SIDES):
            jobs = "1" if side == "one" else "4"
            store = root / f"{side}-{i}" if side in ("one", "four") else active
            (folder / "price.ml").write_text(edited(price, side, i))
            metrics, result = timed(host, command, ["build", folder, "--out", store, "-j", jobs])
            records = audit(result, side)
            # Only the changed rule may alter what a caller proved.
            if side == "rule":
                same = records["price.ml"] == reference["price.ml"]
            else:
                same = records != reference
            if same:
                raise ValueError(f"unexpected statements after {side}")
            observations.append(dict(side=side, round=i + 1, metrics=metrics))
            print(i + 1, side, f"{metrics['seconds']:.3f}s", flush=True)
    if capture.inputs() != driver:
        raise ValueError("the driver changed")
    return dict(host=machine, rounds=rounds, sources=capture.identity(capture.fingerprint(driver)),
                measurements=observations,
                summary={side: trials.summarize(observations, ("four", side), rounds)
                         for side in SIDES if side != "four"})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=4)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new output and a positive even number of rounds")
    with tempfile.TemporaryDirectory(prefix="vox-layers-") as tmp:
        data = collect(Path(tmp).resolve(), args.rounds)
    with args.output.open("x") as out:
        json.dump(data, out, indent=2, sort_keys=True)
        out.write("\n")
