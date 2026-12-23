"""Vox command line, shared by the checkout, Dune and installed package."""
import argparse
from contextlib import redirect_stdout
import json
import os
import re
from pathlib import Path
import sys
import tempfile

from capture import OUT
from contracts import library
import check
import doctor
import diagnostics
import examples
import evidence
import machine_pool
import policy
import project_manifest


def package_version():
    project = Path(__file__).resolve().parents[1] / "aurox" / "dune-project"
    version, = re.findall(r"^\(version ([0-9]+\.[0-9]+\.[0-9]+)\)$", project.read_text(), re.M)
    return version


VERSION = package_version()


def explain(name, profile, as_json):
    approved = policy.reviewed()["statements"]
    files = [Path("aurox/vox.json")]
    if profile == "vox":
        files.insert(0, Path("vox/contracts.json"))
    else:
        # The installed library replays only its own AnTT claims.
        approved = {"antt": {key: approved["antt"][key] for key in library.claims}}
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


def diagnose(args, profile):
    import editor
    file = args.file or ("parallel.ml" if profile == "aurox" else "lib/parallel.ml")
    text = sys.stdin.read() if args.stdin else None
    if args.using and not (args.file or args.module):
        raise ValueError("--using needs a caller file")
    if args.module and (args.file or args.example):
        raise ValueError("use --module FILE.ml on its own or with --stdin or --run")
    try:
        source = editor.logical(args.origin / file if args.file else file)
    except ValueError:
        source = None
    if args.module or args.using or (args.file and file.endswith(".ml") and source not in editor.RULES):
        import module_diagnostic
        if args.example:
            raise ValueError("--example requires a reviewed project file")
        display = args.module or file
        if args.max_elements < 0:
            raise ValueError("expected a nonnegative --max-elements budget")
        path = args.origin / display
        text, issue = module_diagnostic.diagnose(path, text=text, run=args.run, max_elements=args.max_elements,
                                                 project=project_manifest.select(path, args.using))
        action = "vox prove"
    else:
        if source is None:
            raise ValueError("expected a project path or an OxCaml implementation")
        text, issue = editor.diagnose(source, text=text, example=args.example, run=args.run)
        display, action = str(editor.relative(source)), "vox check"
    if not args.json:
        if issue:
            print(issue, file=sys.stderr)
        else:
            print("No diagnostic for", display, f"— run {action} for proof.")
    data = dict(file=str(display), proof=False,
                diagnostics=[issue.lsp(text)] if issue else [])
    return (1 if issue and issue.category != "manual" else 0), data


def data_requirements(result, prefix="", *, stream=None):
    import module_api
    module_api.show_selections(result, prefix, stream)
    calls = result.get("parallel", {}).get("calls", {})
    for fn, site in (*calls.items(), *result.get("entryPoints", {}).items()):
        if keys := machine_pool.parameters(site):
            order = reversed(keys) if "ranges" in site else keys
            labels = " then ".join("~" + k for k in order)
            when = " after input acceptance" if "validator" in site else ""
            print(f"{prefix}{fn} checks {labels}{when} and rejects nonpositive values.", file=stream)
        if pool := site.get("pool"):
            print(f"{prefix}{fn} requires {pool['name']} on its owning coordinator "
                  "inside with_pool with no other active batch.", file=stream)
    for name, spec in result.get("callbacks", {}).items():
        for i in spec["positions"]:
            conditions = ", ".join(spec["requires"])
            print(f"{prefix}{name} assumes argument {i} is {conditions}.", file=stream)
    for fn, calls in result.get("callSites", {}).items():
        for site in calls:
            line, col = site["span"][0]
            print(f"{prefix}{fn} calls {site['name']} at {line}:{col+1} under {site['requires']}.",
                  file=stream)


def conditions(result, prefix="", *, stream=None):
    data_requirements(result, prefix, stream=stream)
    if dependency := result.get("dependency"):
        conditions(dependency, prefix + dependency["unit"] + ".", stream=stream)
        for step in dependency["wraps"]:
            line, col = step["span"][0]
            print(f"{prefix}{dependency['file']}:{line}:{col+1} uses explicit modular arithmetic.", file=stream)
    for name, sites in result.get("assertions", {}).items():
        for (line, col), _ in sites:
            print(f"{prefix}{name} asserts a condition at {line}:{col+1}.", file=stream)
    if "contracts" in result:
        from machine_contract import describe
        for line in describe(result["contracts"]):
            print(prefix + line, file=stream)


def array_claims(result, *, detail):
    seen = set()
    for key in ("traversals", "folds", "searches", "parallel"):
        group = result.get(key)
        if not group:
            continue
        if detail:
            for fn, call in group["calls"].items():
                promises = result.get("contracts", {}).get(fn, {})
                if key == "searches":
                    from machine_search import Search
                    operation = Search(call["operation"])
                    print(f"{fn} uses {operation.value}. {operation.statement(promises)}")
                    continue
                if key == "folds":
                    invariant = promises.get("invariant", {}).get("name", "integer bounds")
                    final = promises.get("ensures", {}).get("name", "integer bounds")
                    operation = "a private counter in a for loop" if "cell" in call else call["operation"]
                    update = f", {promises['step']['name']} at every step" if "step" in promises else ""
                    print(f"{fn} uses {operation}. Proved {invariant} at every prefix{update} and {final} on return.")
                    continue
                each = promises.get("ensures_each")
                same = promises.get("same_as")
                guarantee = (f"same length and values as {same['name']}" if same else
                             f"every position satisfies {each['name']}" if each else
                             "every result is true" if call["requiresTrue"] else
                             "values or least-index failure" if call["failures"] else "ordered values")
                settings = ""
                if "jobs" in call:
                    dynamic = machine_pool.parameters(call)
                    if dynamic:
                        settings = " with " + ", ".join(
                            f"~{k} from the caller" if k in dynamic else f"~{k}:{call[k]}"
                            for k in machine_pool.SCHEDULE)
                    else:
                        settings = f" with {call['jobs']} requested domains, grain {call['grain']}"
                if "ranges" in call:
                    print(f"{fn} uses {call['operation']}{settings}. Proved one writer per slot "
                          f"and {guarantee} after all workers finish.")
                elif "storage" in call:
                    print(f"{fn} fills a private array. Proved every slot is written in order and {guarantee}.")
                else:
                    print(f"{fn} uses {call['operation']}{settings}. Proved {guarantee}.")
        for assumption in group["assumptions"]:
            if assumption not in seen:
                print("Assumes", assumption)
                seen.add(assumption)


def assumptions(result, file):
    for step in result.get("wraps", []):
        line, col = step["span"][0]
        print(f"{file.name}:{line}:{col+1} uses explicit modular arithmetic.")
    conditions(result)


def check_sources(args):
    import expectations
    import file_check
    import reviews

    expected = expectations.parse(args.expect)
    requested = reviews.parse(args.review)

    def show(report, file):
        file_check.show(report)
        checked = report["evidence"]
        assumptions(checked, file)
        array_claims(checked, detail=False)
        print("Proof directory", checked["directory"])

    project = args.project.is_dir()
    if project:
        if args.using:
            raise ValueError("list each library in vox.project.json for a project check")
        result = file_check.project(args.project, args.cases, args.jobs)
        reports = result["checks"]
    else:
        root = args.origin / "_build" / "vox"
        module = project_manifest.select(args.project, args.using, only=args.only)
        result = file_check.check(module, root, args.cases, args.jobs)
        reports = [*result.get("libraries", ()), result]
    source = "vox.project.json" if project else args.project.name
    if expected:
        matched = expectations.compare(expected, reports, source)
    if requested:
        inspected = reviews.compare(requested, reports, source)
    if args.summary:
        result = file_check.summary(reports)
        if not args.json:
            file_check.show_summary(result)
    elif not args.json:
        if project:
            selection = result["project"]
            for name, report in zip(selection["modules"], reports, strict=True):
                print("Target", name)
                show(report, args.project / name)
            print("Link directory", selection["directory"])
        else:
            for report in reports:
                show(report, args.project.with_name(report["files"][-1]["file"]))
    if expected:
        result["expectations"] = matched
        if not args.json:
            for item in matched:
                print("Confirmed", item["function"], item["promise"])
    if requested:
        result["reviews"] = inspected
        if not args.json:
            reviews.show(inspected)
    return 0, result


def execute(args, profile):
    if args.command == "functions":
        import outline
        result = outline.read(args.origin / args.file, stdin=args.stdin)
        if not args.json:
            for function in result["functions"]:
                print(function["name"])
        return 0, result
    if args.command == "check" and args.project is not None:
        return check_sources(args)
    if args.command == "verify" and args.project is not None:
        import project_build
        dest = args.origin / args.id if args.id else None
        result = project_build.verify(args.origin / args.project, dest)
        if not args.json:
            print("Consistent project", result["directory"])
            for file, entry in result["modules"].items():
                conditions(entry, file + " ")
        return 0, result
    if args.command == "verify" and args.module is not None:
        import author
        result = author.verify_all(project_manifest.select(args.module, args.using, only=args.only), args.folder)
        if not args.json:
            print("Consistent with", args.module, "and its proof inputs.")
            conditions(result)
        return 0, result
    if args.command == "build":
        if args.project.is_dir():
            if args.using:
                raise ValueError("list each library in vox.project.json for a project build")
            import project_build
            result = project_build.build(args.project, args.out, args.cases, args.jobs)
        else:
            import project_build
            root = args.out or args.origin / "_build" / "vox"
            result = project_build.single(project_manifest.select(args.project, args.using), root, args.cases, args.jobs)
        if not args.json:
            # stdout is a single directory used in shell substitutions.
            conditions(result, stream=sys.stderr)
            for file, entry in result.get("modules", {}).items():
                conditions(entry, file + " ", stream=sys.stderr)
            print(result["directory"])
        return 0, result
    if args.command == "model":
        if args.split and (not args.goal or args.using):
            raise ValueError("--split requires --goal FUNCTION on one OxCaml data module")
        module = project_manifest.select(args.project, args.using)
        result = module.model(args.cases, goals_only=args.goal is not None)
        if args.goal is not None:
            goal = result.get("goals", {}).get(args.goal)
            if not goal:
                raise ValueError(f"expected a generated obligation on an exported function, got {args.goal}")
            if args.split:
                import lower
                import module_api
                if "target" in result:
                    raise ValueError("use --goal without --split for machine or parallel operations")
                file = args.project.name
                body = module_api.declarations(file, result["capture"])
                goal = dict(goal, template=lower.split_goal(file, body, args.goal, args.cases))
            if not args.json:
                conditions(result, "-- ")
                for line in goal["goal"].splitlines():
                    print("--", line)
                print(goal["template"], end="")
            import module_api
            goal = dict(goal, **module_api.conditions(result))
            return 0, dict(proof=False, function=args.goal, **goal)
        if not args.json:
            if "target" not in result or "groups" in result:
                conditions(result, "-- ")
            else:
                data_requirements(result, "-- ")
            print(result["code"], end="")
        return 0, result
    if args.command == "prove":
        import author
        if args.project.suffix == ".ml" and not args.project.is_dir() and not args.recall:
            module = project_manifest.select(args.project, args.using)
            result = author.prove_all(module, args.out, args.jobs, budget=args.cases)
        elif args.using:
            raise ValueError("--using requires an OxCaml file")
        else:
            result = author.prove(args.project, args.out, args.jobs, is_recall=args.recall, budget=args.cases)
        if not args.json:
            count = len(result["claims"])
            noun = "claim" if count == 1 else "claims"
            print(f"AnTT kernels new and proved checked {count} {noun} without axioms.")
            assumptions(result, args.project)
            array_claims(result, detail=True)
            batch = result.get("parallel")
            if batch:
                print("Scheduler statements match the reviewed contract. See result.json for all types.")
                print("Link before the client", *batch["runtime"])
            for claim in result.get("targets", ["law"]):
                if batch and claim in batch["scheduler"]:
                    continue
                if claim in result.get("written", {}):
                    print(result["written"][claim])
                print(claim, result["statements"][claim])
            print("Proof directory", result["directory"])
        return 0, result
    if args.command == "diagnose":
        return diagnose(args, profile)
    if args.command == "explain":
        return 0, explain(args.name, profile, args.json)
    if args.command == "doctor":
        tools = doctor.editor() if args.editor else doctor.tools(profile)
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


def main(here=None):
    parser = argparse.ArgumentParser(prog="vox", description="Verify parallel OxCaml programs.")
    parser.add_argument("--version", action="version", version="vox " + VERSION)
    sub = parser.add_subparsers(dest="command", required=True)

    def command(name, help_text):
        p = sub.add_parser(name, help=help_text, description=help_text)
        p.add_argument("--json", action="store_true", help="emit machine-readable output")
        return p

    functions = command("functions", "List top-level OxCaml functions without running the program.")
    functions.add_argument("file", type=Path, metavar="FILE.ml")
    functions.add_argument("--stdin", action="store_true", help="parse an editor buffer instead of disk")
    suite = command("check", "Check an OxCaml file or project. Omit the path for the full suite.")
    suite.add_argument("project", type=Path, nargs="?", metavar="FILE.ml|DIR",
                       help="show claims by function for one file or a vox.project.json directory")
    suite.add_argument("--summary", action="store_true",
                       help="show target function and claim counts for FILE.ml or DIR")
    suite.add_argument("--review", action="append", default=[], metavar="UNIT.NAME[=SHA256]",
                       help="describe a public contract or require its reviewed digest")
    suite.add_argument("--expect", action="append", default=[], metavar="RULE",
                       help="require a named public result, for example 'Dial.limit ensures correct'. Repeat for more")
    suite.add_argument("--cases", type=int, help="case budget per target (default 4096)")
    suite.add_argument("--dune", action="store_true", help=argparse.SUPPRESS)
    suite.add_argument("--timeout", type=float, help="total suite budget in seconds (without a path)")
    model = command("model", "Print AnTT for an OxCaml module and read its adjacent .mli if present.")
    model.add_argument("project", type=Path, metavar="FILE.ml")
    model.add_argument("--split", action="store_true",
                       help="draft a clause per case for a data goal, with unchecked suggestions")
    model.add_argument("--goal", metavar="FUNCTION",
                       help="print an exact proof template for an exported obligation")
    project = command("prove", "Check FILE.ml with optional FILE.mli and FILE.antt, or a decision project.")
    project.add_argument("project", type=Path, help="source file or project directory")
    project.add_argument("--out", type=Path, help="new directory for the model, log and result")
    project.add_argument("--recall", action="store_true", help="use verified.ml and recall.ml from a TypeSec project")
    build = command("build", "Return a verified native directory, reusing a consistent local proof.")
    build.add_argument("project", type=Path, metavar="FILE.ml|DIR",
                       help="one module or a directory containing vox.project.json")
    build.add_argument("--out", type=Path, help="local build store (default _build/vox)")
    for c in (suite, project, build):
        c.add_argument("-j", "--jobs", type=int, default=8)
    for c in (model, project, build):
        c.add_argument("--cases", type=int, default=4096,
                       help="budget for cases, machine proof paths and copies of a bound (default 4096)")
    verify = command("verify", "Check saved evidence against current sources offline.")
    verify.add_argument("id", nargs="?", help="evidence ID (default latest), or proof folder with --module")
    target = verify.add_mutually_exclusive_group()
    target.add_argument("--module", type=Path, metavar="FILE.ml", help="check a saved module proof")
    target.add_argument("--project", type=Path, metavar="DIR",
                        help="verify a project link directory (default last successful build)")
    show = command("explain", "Read a public contract or the exact type of a claim.")
    show.add_argument("name", nargs="?", help="binding or theorem, for example count or histogram_ok")
    setup = command("doctor", "Locate the pinned compilers and replay tools.")
    setup.add_argument("--editor", action="store_true",
                       help="compile a native object and check a tiny AnTT proof with the editor tools")
    scan = command("diagnose", "Check a file or buffer and locate failed obligations.")
    for c in (suite, verify):
        c.add_argument("--only", metavar="FUNCTION", help="check or replay just one function and its dependencies")
    for c in (model, project, build, verify, scan, suite):
        c.add_argument("--using", type=Path, metavar="LIBRARY.ml", action="append", default=[],
                       help="check calls against a library with its own .mli (repeat for several)")
    scan.add_argument("file", nargs="?", help="project source path, default parallel.ml")
    scan.add_argument("--module", metavar="FILE.ml", help="use the general reader for a single module")
    scan.add_argument("--stdin", action="store_true", help="read the complete unsaved buffer")
    scan.add_argument("--example", choices=sorted(examples.CHANGES | examples.FIRST_EXAMPLES),
                      help="try a source edit in memory")
    scan.add_argument("--run", action="store_true", help="replay an arithmetic witness or try small data inputs in native code")
    scan.add_argument("--max-elements", default=1_048_576, type=int,
                      help="maximum total input, scratch and result array lengths for --module --run (1048576)")
    session = sub.add_parser("editor", help="Check selected functions on a private editor connection.")
    session.add_argument("--progress", action="store_true", help="report stages before each reply")
    sub.add_parser("lsp", help="Serve editor diagnostics on stdio.")
    args = parser.parse_args()
    profile = "aurox" if "VOX_AUROX" in os.environ else "vox"
    try:
        origin = here or Path.cwd()
        args.origin = origin
        if getattr(args, "using", None):
            if args.command == "verify" and args.module is None:
                raise ValueError("--using requires --module for offline verification")
            args.using = [origin / file for file in args.using]
        if args.command == "verify" and args.module is not None:
            if not args.id:
                raise ValueError("provide the proof folder after --module FILE.ml")
            args.module = origin / args.module
            args.folder = origin / args.id
        sources = args.command == "check" and args.project is not None
        if getattr(args, "only", None) is not None:
            if args.command == "verify" and args.module is None:
                raise ValueError("--only requires --module FILE.ml when replaying evidence")
            if args.command == "check" and (not sources or (origin / args.project).is_dir()):
                raise ValueError("--only requires one .ml file")
        if sources:
            if args.dune or args.timeout is not None:
                raise ValueError("use check FILE.ml or check DIR without --dune or --timeout")
            if args.project.suffix != ".ml" and not (origin / args.project).is_dir():
                raise ValueError("provide a .ml file or a directory containing vox.project.json")
            if args.cases is None:
                args.cases = 4096
        elif args.command == "check" and args.review:
            raise ValueError("--review requires a caller FILE.ml or a project directory")
        elif args.command == "check" and args.expect:
            raise ValueError("--expect requires a caller FILE.ml or a project directory")
        elif args.command == "check" and args.summary:
            raise ValueError("--summary requires a caller FILE.ml or a project directory")
        elif args.command == "check" and (args.using or args.cases is not None):
            raise ValueError("--using and --cases require a caller FILE.ml")
        if sources or args.command in ("model", "prove", "build"):
            if args.cases < 0:
                raise ValueError("expected a nonnegative case budget")
            # The launcher operates in the checkout or the unpacked tool
            # tree. All project and output paths belong to the caller.
            args.project = origin / args.project
            if getattr(args, "out", None) is not None:
                args.out = origin / args.out
        if args.command in ("check", "prove", "build", "model", "doctor", "diagnose", "lsp", "functions", "editor"):
            minimal = sources or args.command in ("functions", "editor", "prove", "build")
            doctor.environment(compiler_only=bool(minimal or (args.command == "doctor" and args.editor)))
        if sources or args.command in ("prove", "build"):
            os.environ["VOX_JOBS"] = str(args.jobs)
        if args.command == "editor":
            import editor_session
            sys.exit(editor_session.start(origin, progress=args.progress))
        if args.command == "lsp":
            import lsp
            sys.exit(lsp.serve(origin=origin))
        status, data = execute(args, profile)
    except KeyboardInterrupt:
        sys.exit("Vox interrupted. Check inconclusive.")
    except diagnostics.Issue as exc:
        status, data = diagnostics.failure(exc, args.command)
        issues = [exc, *exc.related]
        if not getattr(args, "json", False):
            for issue in issues:
                print(issue, file=sys.stderr)
            if args.command == "check" and args.project is not None:
                from file_check import next_step
                if tip := next_step(exc, args.project, args.using, args.origin):
                    print(tip, file=sys.stderr)
    except (ValueError, RuntimeError, KeyError, TypeError, OSError) as exc:
        status, data = diagnostics.failure(exc, args.command)
        if not getattr(args, "json", False):
            print(data["code"], "Vox", args.command, "failed.", exc, file=sys.stderr)
    if getattr(args, "json", False):
        print(json.dumps(data, ensure_ascii=False, sort_keys=True))
    sys.exit(status)


if __name__ == "__main__":
    main()
