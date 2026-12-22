"""Show precisely which claims apply to each captured function."""
import json
import shlex
from pathlib import Path

import capture
import expectations
import module_api
import project_build
import user_program


# Keys are the names emitted by the checked proof generators. A hand
# proof of an exact goal and a law stated by its author are distinct.
LABELS = {"safe": "safety", "check": "property", "contract": "contract", "entry": "validated entry",
          "calls": "call conditions", "linked": "instantiated law",
          "keeps": "rule for callers", "proof": "exact goal", "law": "author's law", "lifted": "batch property"}


def subject(claim, target):
    if target.startswith("Link.Provider.Code."):
        return "provider", target.removeprefix("Link.Provider.Code.")
    if target.startswith("Client."):
        return "client", target.removeprefix("Client.")
    return ("provider" if claim.startswith("Provider.") else "client"), target


def authored(folder, evidence, file):
    name = file.with_suffix(".antt").name
    source = "source/" + name
    if source not in evidence["sources"]:
        return {}
    data = (folder / source).read_bytes()
    if capture.digest(data) != evidence["sources"][source]:
        raise ValueError("changed proof source while reporting " + name)
    return {key: dict(file=name, span=span)
            for key, _, _, span in user_program.requests(data.decode())}


def captured(evidence):
    """Use the very annotations and proofs named by the audited evidence."""
    folder = Path(evidence["directory"])
    native = json.loads((folder / "native.json").read_bytes())
    if capture.identity(native) != evidence["capture"]:
        raise ValueError("changed native capture while reporting the result")
    return native


def files(project, evidence):
    native = captured(evidence)
    folder = Path(evidence["directory"])
    groups = [("client", project.file, native)]
    if "relies" not in evidence:
        # A data library is checked in the same run as its caller.
        groups[:0] = [("provider", library.file, report)
                      for library, report in zip(project.closure, native.get("libraries", ()), strict=True)]
    units, functions, sources = [], {}, {}
    for role, path, report in groups:
        rows = []
        sources[role] = authored(folder, evidence, path)
        for d in module_api.declarations(path.name, report):
            if d["kind"] == "function":
                row = dict(name=d["name"], span=d["span"], public=d.get("public", True), claims=[])
                if promise := expectations.promise(d):
                    row["promise"] = promise
                rows.append(row)
                functions[role, d["name"]] = row
        if scope := report.get("selection"):
            public = {export["name"] for export in scope.get("exports", ())}
            for item in scope["outside"]:
                if item["kind"] == "function":
                    rows.append(dict(name=item["name"], span=item["span"], claims=[],
                                     public="signature" not in report or item["name"] in public,
                                     outside=True))
            rows.sort(key=lambda r: r["span"])
        units.append(dict(file=path.name, role=role, unit=report["unit"], functions=rows))

    scheduler = evidence.get("parallel", {}).get("scheduler", [])
    for claim in evidence["claims"]:
        if claim in scheduler:
            continue
        role, name = subject(claim, evidence["targets"][claim])
        leaf = claim.split(".")[-1]
        kind, _, target = leaf.partition("_")
        if (role, name) not in functions or target != name or kind not in LABELS:
            raise ValueError("unrecognized proof target " + claim)
        item = dict(claim=claim, kind=kind, origin="generated")
        if kind == "entry":
            route = evidence["entryPoints"][name]
            item["validator"] = route["validator"]["name"]
            item["worker"] = route["worker"]["name"]
            item["using"] = route["worker"]["claim"]
            if "pool" in route:
                item["pool"] = route["pool"]
            if item["using"] not in evidence["claims"]:
                raise ValueError("missing checked worker for " + claim)
        if kind == "lifted":
            cell = evidence["parallel"]["calls"][name]["mapping"]["name"]
            via = "proof_" + cell
            if via not in sources[role] or via not in evidence["claims"]:
                raise ValueError("missing element theorem for " + claim)
            item["using"] = via
        if kind in ("proof", "law"):
            if leaf not in sources[role]:
                raise ValueError("missing source for " + claim)
            item.update(origin="companion", **sources[role][leaf])
        functions[role, name]["claims"].append(item)
    return units


def entry(checked):
    result = dict(format="vox-file-check-1", proof=True, reused=not checked.fresh,
                  key=capture.identity(checked.key),
                  files=files(checked.project, checked.proof), evidence=checked.proof)
    if checked.source:
        result["replaySource"] = checked.source
    return result


def check(project, root, cases, jobs, *, readers=None, progress=None):
    """Report a module, with one report for each library that has its own proof."""
    *libraries, module = map(entry, project_build.prove([project], root, cases, jobs,
                                                        readers=readers, progress=progress))
    if libraries:
        module["libraries"] = libraries
    return module


def project(folder, cases, jobs):
    result, entries = project_build.checked(folder, None, cases, jobs)
    return dict(format="vox-project-check-1", proof=True, project=result, checks=list(map(entry, entries)))


def counts(functions):
    items = [claim for fn in functions for claim in fn["claims"]]
    return dict(functions=len(functions), direct=sum(bool(fn["claims"]) for fn in functions),
                generated=sum(c["origin"] == "generated" for c in items),
                proofs=sum(c["kind"] == "proof" for c in items),
                laws=sum(c["kind"] == "law" for c in items))


def summary(checks):
    """Only count a definition when its file is itself a target.

    A data library may be proved again for several different clients.
    A scheduler can contribute many claims for one source function.
    Neither should change the counts for those clients.
    """
    rows, definitions = [], []
    for check in checks:
        *providers, client = check["files"]
        functions = client["functions"]
        definitions.extend(functions)
        row = dict(file=client["file"], key=check["key"], reused=check["reused"],
                   counts=counts(functions),
                   without=[fn["name"] for fn in functions if not fn["claims"]])
        if scopes := check.get("evidence", {}).get("selections"):
            row["selections"] = scopes
        evidence = check.get("evidence", {})
        if using := [p["file"] for p in providers] or [
                library["file"] for library in evidence.get("libraries", {}).values()]:
            row["using"] = using
        if "replaySource" in check:
            row["replaySource"] = check["replaySource"]
        rows.append(row)
    return dict(format="vox-check-summary-1", targets=rows, counts=counts(definitions))


def show_summary(report):
    print("Target functions with a direct claim")
    for row in report["targets"]:
        n = row["counts"]
        status = "reused" if row["reused"] else "recompiled, same proof" if "replaySource" in row else "built"
        source = row["file"]
        if "using" in row:
            source += " using " + ", ".join(row["using"])
        print(f"  {n['direct']:>3} / {n['functions']:<3}  {source} ({status})")
        module_api.show_selections(row, "             ")
        if row["without"]:
            print("             No direct claim for", ", ".join(row["without"]))
    n = report["counts"]
    print(f"{n['direct']} of {n['functions']} target functions have a direct claim.")
    print(f"Generated claims {n['generated']}, hand proofs {n['proofs']}, author's laws {n['laws']}.")
    print("Counts exclude scheduler claims and provider copies.")
    print("Omit --summary for the claims, assumptions and proof locations.")


def next_step(issue, project, using, origin):
    """Suggest a local action. Checking a file never runs a failing program."""
    if issue.code == "V201":
        return "Vox cannot check this construct yet. No proof was issued."
    if issue.code == "V402":
        return "The proof budget ran out. The result is inconclusive."
    if issue.code not in ("V110", "V302"):
        return None
    if issue.code == "V302" and issue.path.endswith(".antt"):
        return "This proof is incomplete. Check the obligation and the proposed proof."
    if issue.code == "V110":
        why = "The model found a counterexample."
    else:
        why = "The proof is incomplete. A small input may help explain why."
    if project.suffix != ".ml" or Path(issue.path).name != project.name:
        return why

    def path(file):
        name = str(file.relative_to(origin) if file.is_relative_to(origin) else file)
        return "./" + name if name.startswith("-") else name

    args = ["vox", "diagnose", "--module", path(project)]
    for library in using or ():
        args.extend(["--using", path(library)])
    # Print a copyable shell command, including paths with quotes or spaces.
    return why + " To test trusted code locally, run\n  " + shlex.join([*args, "--run"])


def describe(item):
    label = LABELS[item["kind"]]
    if item["origin"] == "companion":
        leaf = item["claim"].split(".")[-1]
        source = f"{item['file']}:{item['span'][0][0]}"
        return f"{label} {leaf} in {source}"
    if item["kind"] == "entry":
        return f"{label} by Vox using {item['validator']} then {item['worker']}"
    if item["kind"] == "lifted":
        return label + " from " + item["using"]
    if item["kind"] == "linked":
        return label
    return label + " by Vox"


def show(result):
    evidence = result["evidence"]
    scheduler = evidence.get("parallel", {}).get("scheduler", [])
    count = len(evidence["claims"]) - len(scheduler)
    noun = "claim" if count == 1 else "claims"
    extra = f" and {len(scheduler)} scheduler claims" if scheduler else ""
    if result["reused"]:
        print(f"Reused local evidence for {count} {noun}{extra} checked by both AnTT kernels without axioms.")
    else:
        print(f"Both AnTT kernels checked {count} {noun}{extra} without axioms.")
    if "replaySource" in result:
        print("The generated proof is unchanged, so this build shares an earlier kernel run.")
    for unit in result["files"]:
        print(unit["file"])
        for fn in unit["functions"]:
            line = fn["span"][0][0]
            name = fn["name"] + ("" if fn["public"] else " (private)")
            if fn.get("outside"):
                continue  # The list of omissions includes initializers and functions.
            labels = ", ".join(map(describe, fn["claims"])) or "no direct claim"
            print(f"  {line:>4}  {name}  {labels}")
    if assumed := sorted({rule for rules in evidence.get("assumes", {}).values() for rule in rules}):
        print("Relies on the rules of", ", ".join(assumed) + ". Each library has its own proof.")
    if hypotheses := evidence.get("hypotheses"):
        print("The linked proof uses", ", ".join(hypotheses))
    kinds = {item["kind"] for unit in result["files"] for fn in unit["functions"]
             for item in fn["claims"]}
    has_assertions = evidence.get("assertions") or evidence.get("dependency", {}).get("assertions")
    if has_assertions:
        print("Claims cover assertions on each path they reach under the stated conditions.")
    elif kinds == {"safe"}:
        print("Safety only. To check which answer you get, add a Boolean property "
              "with [@@vox.check] or a result predicate such as [@@vox.ensures right].")
