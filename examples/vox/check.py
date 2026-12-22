"""Compile the Guide's complete programs against a separately installed package."""
import argparse
from pathlib import Path
import os
import shutil
import subprocess
import tempfile


def run(name, source, expected):
    with tempfile.TemporaryDirectory(prefix="vox-guide-") as folder:
        file = Path(folder) / (name + ".ml")
        file.write_text(source)
        subprocess.run(["ocamlfind", "ocamlopt", "-package", "aurox", "-linkpkg",
                        file.name, "-o", name], cwd=folder, check=True)
        for jobs in (1, 8):
            env = dict(os.environ, LEANOX_MAX_DOMAINS=str(jobs))
            output = subprocess.check_output([file.with_suffix("")], env=env, text=True)
            if output != expected:
                raise ValueError(f"{name} with cap {jobs}: {output!r}")
        print(f"Checked {name} at one and multiple domains")


def examples():
    directory = Path(__file__).resolve().parent
    cases = {
        "squares": "".join(f"{i} -> {i*i}\n" for i in range(10)) + "sum = 285\n",
        "errors": "first error = 5\nnext batch = 12 rows\n",
        "bins": "i 4\nm 1\np 2\ns 4\n",
        "prefix": "limit 2 failed on C\nlimit 0 failed on C\nB, B\n",
    }
    for name, expected in cases.items():
        code = (directory / (name + ".ml")).read_text()
        run(name, code, expected)
        if name == "bins":
            if code.count("Scheduler.Pooled") != 1:
                raise ValueError("Update the scheduler exercise")
            run("fresh", code.replace("Scheduler.Pooled", "Scheduler.Fresh"), expected)
        if name == "prefix":
            if code.count("~jobs:3 ~grain:4") != 1:
                raise ValueError("Update the ordered selection exercise")
            flat = code.replace("~grain:4", "~grain:1")
            run("flat", flat, expected)
            run("single", flat.replace("~jobs:3", "~jobs:1"), expected)


def installed(package, prefix):
    subprocess.run(["dune", "install", "--root", package, "--profile", "release",
                    "--prefix", prefix, "aurox"], check=True)
    # Expose the standard library (including threads) and this installation.
    # A missing package cannot pass via an older copy in the switch.
    stdlib = subprocess.check_output(["ocamlc", "-where"], text=True).strip()
    config = prefix / "findlib.conf"
    config.write_text(f'destdir="{prefix}/lib"\npath="{stdlib}{os.pathsep}{prefix}/lib"\n')
    os.environ.pop("OCAMLPATH", None)
    os.environ["OCAMLFIND_CONF"] = str(config)
    folder = subprocess.check_output(["ocamlfind", "query", "aurox"], text=True).strip()
    if not Path(folder).samefile(prefix / "lib/aurox"):
        raise ValueError(f"ocamlfind selected the wrong Aurox package at {folder}")
    # Test the documented command in a shell with this installation
    # first on PATH. An older command may already be in the switch.
    os.environ["PATH"] = str(prefix / "bin") + os.pathsep + os.environ["PATH"]
    command = "vox"
    found = shutil.which(command)
    if not found or not Path(found).samefile(prefix / "bin/vox"):
        raise ValueError(f"expected the installed vox command, found {found}")
    # Inside the checkout the launcher intentionally selects the local
    # driver. Exercise the installed copy in a directory of its own.
    release = subprocess.check_output(["ocamlfind", "query", "-format", "%v", "aurox"],
                                      text=True).strip()
    version = subprocess.check_output([command, "--version"], cwd=prefix, text=True).strip()
    if version != "vox " + release:
        raise ValueError(f"installed {version} disagrees with Aurox {release}")
    print(version)
    subprocess.run([command, "explain", "Aurox.Parallel.init"], cwd=prefix, check=True)
    subprocess.run([command, "explain", "Recall.search"], cwd=prefix, check=True)
    frequencies = package / "_build/default/frequencies.exe"
    output = subprocess.check_output([frequencies, "-j", "2", "-g", "1", "--pooled"],
                                     input=b"zoo\n")
    if output != b"0a\t1\n6f\t2\n7a\t1\n":
        raise ValueError(f"unexpected byte counts {output!r}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", type=Path, help="test a package in a temporary prefix")
    parser.add_argument("--typesec", type=Path, help="also test the pinned TypeSec policy")
    parser.add_argument("--first", type=int, help="prove the first program with this many jobs")
    parser.add_argument("--programs", type=int, help="check authored modules with this many jobs")
    parser.add_argument("--circuit", type=int, help="check a client and a replaceable provider")
    parser.add_argument("--bounds", type=int, help="check the cursor and native counterexamples")
    parser.add_argument("--parallel", type=int, help="prove parallel callbacks and replay their failures")
    parser.add_argument("--station", type=int, help="check a project with a shared provider")
    parser.add_argument("--bands", type=int, help="check arithmetic on record fields")
    parser.add_argument("--quotas", type=int, help="check arithmetic in record updates")
    parser.add_argument("--inventory", type=int, help="check arrays of signed records")
    parser.add_argument("--parcel", type=int, help="check aliases and ordered alternatives")
    parser.add_argument("--shift", type=int, help="check guarded selection and first match")
    parser.add_argument("--meter", type=int, help="check guarded option workers")
    parser.add_argument("--window", type=int, help="check direct and parallel array results")
    parser.add_argument("--words", type=int, help="write disjoint ranges of one array")
    parser.add_argument("--fares", type=int, help="detect a change to a verified predicate")
    parser.add_argument("--checkout", type=int, help="follow a price rule through four modules")
    parser.add_argument("--postage", type=int, help="keep a public result in a build")
    parser.add_argument("--cinema", type=int, help="check the public boundary of a selected library")
    parser.add_argument("--radio", type=int, help="verify selected functions in an executable module")
    parser.add_argument("--tickets", type=int, help="check data before inspecting worker settings")
    parser.add_argument("--photos", type=int, help="pass a pool into a guarded parallel worker")
    parser.add_argument("--telemetry", type=int, help="guard a parallel call and its publication")
    parser.add_argument("--intake", type=int, help="discharge a precondition at the public call")
    parser.add_argument("--counters", type=int, help="protect every worker with a universal check")
    parser.add_argument("--frames", type=int, help="check an entire batch or find a bad size")
    parser.add_argument("--offers", type=int, help="return an affordable price or its position")
    parser.add_argument("--latency", type=int, help="find the first request exceeding its budget")
    parser.add_argument("--edges", type=int, help="compare a parallel fill with an existing loop")
    parser.add_argument("--heat", type=int, help="give a parallel fill its schedule at run time")
    parser.add_argument("--negative", type=int, help="compare three implementations of an image negative")
    parser.add_argument("--probes", type=int, help="check a shared polymorphic predicate")
    parser.add_argument("--exposure", type=int, help="check a private output array")
    parser.add_argument("--turnstile", type=int, help="check a local counter and an event rule")
    parser.add_argument("--ledger", type=int, help="check left folds and their invariants")
    parser.add_argument("--limiter", type=int, help="compare a parallel result with a direct reference")
    parser.add_argument("--defaults", type=int, help="check optional values and strict defaults")
    parser.add_argument("--signal", type=int, help="check adjacent readings")
    parser.add_argument("--levels", type=int, help="check assertions in scalar and parallel calls")
    parser.add_argument("--rows", type=int, help="check image rows and colors")
    parser.add_argument("--panel", type=int, help="check one result per callback")
    parser.add_argument("--workbook", type=int, help="check and link the Guide libraries together")
    parser.add_argument("--pixels", type=int, help="check scaled array offsets")
    parser.add_argument("--sensors", type=int, help="check signed readings and comparisons")
    parser.add_argument("--settings", type=int, help="check scheduler arguments")
    parser.add_argument("--teams", type=int, help="check imported data workers")
    parser.add_argument("--duals", type=int, help="map data functions in parallel")
    parser.add_argument("--pools", type=int, help="check reusable workers")
    parser.add_argument("--timers", type=int, help="check mixed modules")
    parser.add_argument("--inbox", type=int, help="check preconditions on algebraic data")
    parser.add_argument("--columns", type=int, help="check data postconditions")
    parser.add_argument("--pipeline", type=int, help="check pure callbacks and list fusion")
    parser.add_argument("--album", type=int, help="check induction on a tree")
    parser.add_argument("--records", type=int, help="check immutable record operations")
    parser.add_argument("--dispatch", type=int, help="check calls across a stock interface")
    parser.add_argument("--contracts", type=int, help="check named preconditions and postconditions")
    parser.add_argument("--optional", type=int, help="check optional readings with signed arithmetic")
    parser.add_argument("--data", type=int, help="check data properties and hand proofs")
    parser.add_argument("--arithmetic", type=int, help="check windows, signed sums and hand proofs")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="guide-install-") as root:
        if args.install:
            installed(args.install, Path(root))
        demos = {"lookup": args.first, "first": args.first, "programs": args.programs, "circuit": args.circuit,
                 "bounds": args.bounds, "parallel": args.parallel, "arithmetic": args.arithmetic,
                 "station": args.station, "data": args.data, "optional": args.optional,
                 "contracts": args.contracts, "dispatch": args.dispatch, "records": args.records,
                 "album": args.album, "pipeline": args.pipeline, "columns": args.columns,
                 "inbox": args.inbox, "timers": args.timers, "pools": args.pools,
                 "duals": args.duals, "teams": args.teams, "settings": args.settings,
                 "sensors": args.sensors, "bands": args.bands, "quotas": args.quotas,
                 "inventory": args.inventory, "pixels": args.pixels, "workbook": args.workbook,
                 "parcel": args.parcel, "shift": args.shift, "meter": args.meter,
                 "panel": args.panel, "rows": args.rows, "levels": args.levels, "signal": args.signal,
                 "defaults": args.defaults, "window": args.window, "limiter": args.limiter,
                 "ledger": args.ledger, "turnstile": args.turnstile, "exposure": args.exposure,
                 "probes": args.probes, "negative": args.negative, "words": args.words,
                 "heat": args.heat, "edges": args.edges, "latency": args.latency, "offers": args.offers,
                 "frames": args.frames, "counters": args.counters,
                 "intake": args.intake, "telemetry": args.telemetry,
                 "photos": args.photos, "tickets": args.tickets,
                 "radio": args.radio, "cinema": args.cinema, "postage": args.postage,
                 "fares": args.fares, "checkout": args.checkout}
        if any(jobs is not None for jobs in demos.values()):
            for example, jobs in demos.items():
                if jobs is not None:
                    script = Path(__file__).resolve().parents[1] / example / "check.py"
                    subprocess.run(["python3", "-B", script, str(jobs)], check=True)
        else:
            examples()
        if args.typesec:
            script = Path(__file__).resolve().parents[1] / "typesec/check.py"
            subprocess.run(["python3", "-B", script, args.typesec], check=True)


if __name__ == "__main__":
    main()
