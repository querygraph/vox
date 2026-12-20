"""Show precisely which claims apply to each captured function."""
import json
from pathlib import Path

import capture
import module_api
import module_cache
import project_build
import user_program


# Keys are the names emitted by the checked proof generators. A hand
# proof of an exact goal and a law stated by its author are distinct.
LABELS = {"safe": "safety", "check": "property", "contract": "contract",
          "calls": "call conditions", "linked": "instantiated law",
          "proof": "exact goal", "law": "author's law"}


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


def files(file, provider, evidence):
    """Use the very annotations and proofs named by the audited evidence."""
    folder = Path(evidence["directory"])
    native = json.loads((folder / "native.json").read_bytes())
    if capture.identity(native) != evidence["capture"]:
        raise ValueError("changed native capture while reporting the result")
    groups = [("client", file, native)]
    if provider:
        groups.insert(0, ("provider", provider, native["provider"]))
    units, functions, sources = [], {}, {}
    for role, path, report in groups:
        rows = []
        sources[role] = authored(folder, evidence, path)
        for d in module_api.declarations(path.name, report):
            if d["kind"] == "function":
                row = dict(name=d["name"], span=d["span"], public=d.get("public", True), claims=[])
                rows.append(row)
                functions[role, d["name"]] = row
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
        if kind in ("proof", "law"):
            if leaf not in sources[role]:
                raise ValueError("missing source for " + claim)
            item.update(origin="companion", **sources[role][leaf])
        functions[role, name]["claims"].append(item)
    return units


def entry(file, provider, evidence, fresh, key):
    return dict(format="vox-file-check-1", proof=True, reused=not fresh, key=key,
                files=files(file, provider, evidence), evidence=evidence)


def check(file, provider, root, cases, jobs):
    return entry(file, provider, *module_cache.checked(file, provider, root, cases, jobs))


def project(folder, cases, jobs):
    """Report each provider in the proof context of the client that used it."""
    result, entries = project_build.checked(folder, None, cases, jobs)
    fresh = set(result["built"])
    checks = [entry(p.file, p.provider, proof, p.file.name in fresh, capture.identity(key))
              for p, key, proof in entries]
    return dict(format="vox-project-check-1", proof=True, project=result, checks=checks)


def describe(item):
    label = LABELS[item["kind"]]
    if item["origin"] == "companion":
        leaf = item["claim"].split(".")[-1]
        source = f"{item['file']}:{item['span'][0][0]}"
        return f"{label} {leaf} in {source}"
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
    for unit in result["files"]:
        print(unit["file"])
        for fn in unit["functions"]:
            line = fn["span"][0][0]
            name = fn["name"] + ("" if fn["public"] else " (private)")
            labels = ", ".join(map(describe, fn["claims"])) or "no direct claim"
            print(f"  {line:>4}  {name}  {labels}")
    if hypotheses := evidence.get("hypotheses"):
        print("The linked proof uses", ", ".join(hypotheses))
