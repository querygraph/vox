"""Vox command line, shared by the checkout, Dune and installed package."""
import argparse
from contextlib import redirect_stdout
import json
import os
from pathlib import Path
import sys
import tempfile

from capture import OUT
import check
import doctor
import evidence
import policy

VERSION = "0.1.0-dev"


def explain(name, profile, as_json):
    approved = policy.reviewed()["statements"]
    files = [Path("aurox/vox.json")]
    if profile == "vox":
        files.insert(0, Path("vox/contracts.json"))
    items = [entry for f in files for entry in evidence.read(f)["contracts"]]
    for item in items:
        if not set(item["claims"]) <= approved["antt"].keys():
            raise ValueError("missing reviewed theorem for " + item["binding"])
    if not name:
        if as_json:
            return items
        for entry in items:
            print(entry["binding"], " — ", entry["ensures"], sep="")
        return
    matches = [entry for entry in items if entry["binding"] == name or
               entry["binding"].endswith("." + name) or name in entry["claims"]]
    if not matches:
        direct = {prover: types[name] for prover, types in approved.items() if name in types}
        if not direct:
            raise ValueError("unknown contract or claim " + name)
        if as_json:
            return direct
        for prover, statement in direct.items():
            print(prover, name, statement)
        return
    selected = matches[0]
    claims = [name] if name in selected["claims"] else selected["claims"]
    statements = {claim: {p: types[claim] for p, types in approved.items() if claim in types}
                  for claim in claims}
    if as_json:
        return dict(selected, statements=statements)
    print(selected["binding"], "in", selected["source"])
    print(selected["ensures"])
    print("Requires", ", ".join(selected["requires"]))
    print("Effects", ", ".join(selected["effects"]))
    print("Reviewed claims", ", ".join(selected["claims"]))
    if name in claims:
        for prover, statement in statements[name].items():
            print(prover, name, statement)


def summary(folder):
    manifest = evidence.read(folder / "manifest.json")
    return dict(evidence=folder.name, directory=str(folder), buildId=manifest["buildId"],
                profile=manifest["profile"],
                results={name: evidence.read(folder / d / "result.json")
                         for name, d in manifest["results"].items()})


def execute(args, profile):
    if args.command == "explain":
        return 0, explain(args.name, profile, args.json)
    if args.command == "doctor":
        tools = doctor.tools(profile)
        if not args.json:
            for name, entry in tools.items():
                print("ok " if entry["ok"] else "ERR", name, entry["detail"])
        return (0 if all(v["ok"] for v in tools.values()) else 2), tools
    if args.command == "check":
        with tempfile.TemporaryDirectory(prefix="vox-dune-") as scratch, redirect_stdout(sys.stderr):
            folder = check.check(Path(scratch) if args.dune else OUT, args.jobs, args.timeout, profile)
            result = summary(folder)
        message = "Dune check passed" if args.dune else f"Published {folder}"
    else:
        folder = evidence.verify(OUT, args.id)
        result = summary(folder)
        message = f"Consistent with current inputs {folder}"
    if result["profile"] != profile:
        raise ValueError("wrong project for this evidence")
    if not args.json:
        print(message)
        for name, r in result["results"].items():
            print(name, len(r["claims"]), "claims, axioms", r["axioms"])
    return 0, result


def main():
    parser = argparse.ArgumentParser(prog="vox", description="Verify parallel OxCaml programs.")
    parser.add_argument("--version", action="version", version="vox " + VERSION)
    sub = parser.add_subparsers(dest="command", required=True)

    def command(name, help_text):
        p = sub.add_parser(name, help=help_text, description=help_text)
        p.add_argument("--json", action="store_true", help="emit machine-readable output")
        return p

    prove = command("check", "Build, replay and publish a complete verification result.")
    prove.add_argument("-j", "--jobs", type=int, default=8)
    prove.add_argument("--dune", action="store_true", help=argparse.SUPPRESS)
    prove.add_argument("--timeout", type=float, help="total check budget in seconds")
    verify = command("verify", "Check saved evidence against current sources offline.")
    verify.add_argument("id", nargs="?", help="evidence ID (default: latest)")
    show = command("explain", "Read a public contract or the exact type of a claim.")
    show.add_argument("name", nargs="?", help="binding or theorem, for example count or histogram_ok")
    command("doctor", "Locate the pinned compilers and replay tools.")
    args = parser.parse_args()
    profile = "aurox" if "VOX_AUROX" in os.environ else "vox"
    try:
        if args.command in ("check", "doctor"):
            doctor.environment()
        status, data = execute(args, profile)
    except KeyboardInterrupt:
        sys.exit("Vox interrupted. Check inconclusive.")
    except (ValueError, RuntimeError, KeyError, TypeError, OSError) as exc:
        status = 2 if isinstance(exc, OSError) else 1
        data = dict(error=str(exc), command=args.command)
        if not args.json:
            print("Vox", args.command, "failed.", exc, file=sys.stderr)
    if args.json:
        print(json.dumps(data, ensure_ascii=False, sort_keys=True))
    sys.exit(status)


if __name__ == "__main__":
    main()
