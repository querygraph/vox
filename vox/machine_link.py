"""Connect a module to the libraries it uses.

Each library is proved in its own run. The caller sees an interface
with the predicates, the visible functions and one rule for each
promised function. It never sees how the library keeps a rule.
A library of pure data stays in the same run as its caller.
"""
from pathlib import Path

import capture
from diagnostics import Issue
import data_link
import machine
import machine_promise
import machine_types
import module_api
import module_parts
import user_program

PREFIX = "Provider."
KEEPS = "keeps_"


def check_provider(name, report):
    if any(d.get("body", {}).get("op") in ("tabulate", "fold", "search") for d in report["declarations"]):
        raise Issue(name, report["declarations"][0]["span"], "V201", "unsupported",
                    "put the immutable array traversal in the client")
    if "parallel" in report:
        raise Issue(name, report["declarations"][0]["span"], "V201", "unsupported",
                    "put the parallel entry point in the client")


def undeclared(file, report, uses):
    names = {module_api.unit(p.file) for p in uses}
    for call in module_api.imports(report["declarations"]):
        if call["unit"] not in names:
            other = call["unit"][0].lower() + call["unit"][1:] + ".ml"
            raise Issue(file, call["span"], "V301", "contract",
                        f"{file} calls {call['unit']}.{call['name']}. Add {other} to the libraries it uses")


def read(project, report, body):
    file = project.file.name
    if project.closure:
        saved = [(lib, native, module_api.declarations(lib.file.name, native))
                 for lib, native in zip(project.closure, report["libraries"], strict=True)]
        every = [d for _, _, definitions in saved for d in definitions]
        for lib, native, _ in saved:
            undeclared(lib.file.name, native, lib.uses)
        undeclared(file, report, project.uses)
        data = "parallel" in report and not all(map(module_parts.scalar, [*body, *every]))
        # Keep the abstract data protocol separate from machine contracts.
        if (not (machine_types.uses(body) or machine_types.uses(every)
                 or any(k in d for d in (*body, *every) for k in machine_types.CONTRACT_KEYS))
                or data and not machine_types.uses(every)):
            if len(saved) > 1:
                raise Issue(file, body[0]["span"], "V201", "unsupported",
                            "use one library of data types at a time")
            if data:
                return data_link.maps(file, project.provider.name, report, body, every)
            return None
        return connect(project, report, body, saved)
    if not machine_types.uses(body):
        return None
    if project.offered:
        check_provider(file, report)
    ordinary, data = module_parts.split(file, body)
    if data:
        return module_parts.Mixed(machine.Module(file, report, ordinary), data)
    return machine.Module(file, report, body, offered=project.offered)


def connect(project, report, body, saved):
    """Give each module only the libraries it names itself."""
    units = {}

    def module(unit, native, definitions, offered):
        file = unit.file.name
        libraries, calls = {}, {}
        for below in unit.uses:
            other = units[module_api.unit(below.file)]
            operations = module_api.operations(file, native, other.report, machine=True)
            libraries[other.unit] = other
            calls[other.unit] = dict(file=other.file, operations=[
                dict(name=d["name"], uid=d["uid"]) for d in operations])
        result = machine.Module(file, native, definitions, libraries=libraries, offered=offered)
        if any(other.target != result.target for other in libraries.values()):
            raise ValueError("provider and caller have different native targets")
        if calls:
            result.extra["libraries"] = calls
        # Name the functions whose rules the proofs of this module assume.
        assumed = {name: [f"{p.unit}.{p.name}" for p in d["context"]]
                   for name, (d, _) in result.functions.items() if d.get("context")}
        if assumed:
            result.extra["assumes"] = assumed
        return result

    for lib, native, definitions in saved:
        units[native["unit"]] = module(lib, native, definitions, True)
    client = module(project, report, body, project.offered)
    client.units = units
    return client


def model(client, budget=4096, provider_manual=(), goals_only=False):
    result = client.model()
    dep = client.provider
    if dep:
        if goals_only:
            provider_manual = set(dep.automatic.values())
        result["providerCode"] = dep.code(budget, provider_manual)
        result["automatic"].update(prefix({k: v for k, v in dep.automatic.items() if v not in provider_manual}))
    elif client.units:
        texts = machine_promise.files(client.libraries.values(), machine.function)
        result["interfaces"] = {name: data.decode() for name, data in texts.items()}
    return result


def prefix(goals):
    return {PREFIX + name: fn for name, fn in goals.items()}


def separate(goals):
    local, imported = {}, {}
    for name, fn in goals.items():
        if name.startswith(PREFIX):
            imported[name.removeprefix(PREFIX)] = fn
        else:
            local[name] = fn
    return local, imported


def prove(program, files, report, budget):
    def unit(module, native):
        name = Path(module.file).with_suffix(".antt").name
        text = files.get("source/" + name)
        targets = user_program.targets(name, text, native, generated=module.automatic,
                                       allow_empty=isinstance(module, data_link.Library))
        if isinstance(module, module_parts.Mixed):
            manual = {fn for key, fn in targets.items() if key.startswith("proof_")}
            targets = module.connected(targets, manual)
        compiled = module.prove(text, budget, targets)
        if module.parallel:
            targets.update(module.scheduler)
        return compiled, targets

    if not program.provider:
        compiled, targets = unit(program, report)
        if program.offers is None:
            return compiled, targets
        program.extra["proved"] = proved(program, files)
        return share(program, compiled, targets)
    other = program.provider
    supplied, claims = unit(other, module_api.library(report))
    local, targets = unit(program, report)
    modules = {"Provider.antt": supplied["Lib.antt"], "Provider/Code.antt": supplied["Code.antt"]}
    local["Lib.antt"] = b"mod Provider\n" + local["Lib.antt"]
    return {**modules, **local}, {**prefix(claims), **targets}


def proved(program, files):
    """The libraries with claims of their own. Each has its own evidence."""
    result = []
    for unit, library in program.units.items():
        law = "source/" + Path(library.file).with_suffix(".antt").name
        if library.offered or law in files or any(d["check"] for d, _ in library.functions.values()):
            result.append(unit)
    return result


def share(program, compiled, targets):
    """Add the interfaces a module reads, and prove the one it offers."""
    promises = program.surface.promises if program.offered else []
    own = [program] if promises else []
    texts = machine_promise.files([*program.libraries.values(), *own], machine.function)
    if texts:
        compiled["Lib.antt"] = b"mod Interface\n" + compiled["Lib.antt"]
    manual = {fn for key, fn in targets.items() if key.startswith("proof_")}
    for d in promises:
        theorem = machine_promise.kept(program, d["name"], manual)
        compiled["Lib.antt"] += ("\n\n" + theorem + "\n").encode()
        targets[KEEPS + d["name"]] = d["name"]
    # Only an interface with rules needs a proof from its library. The
    # caller's own run already checks everything the others define.
    digests = {lib.unit: capture.digest(texts[machine_promise.path(lib.unit)])
               for lib in machine_promise.closure([*program.libraries.values(), *own])
               if lib.surface.promises}
    program.offers = {unit: digest for unit, digest in digests.items() if unit == program.unit}
    program.relies = {unit: digest for unit, digest in digests.items() if unit != program.unit}
    return {**compiled, **texts}, targets


def written(program, targets):
    local, imported = separate(targets)
    goals = program.written(local)
    if program.provider:
        goals.update(prefix(program.provider.written(imported)))
    return goals


def audit(program, targets, statements):
    if program.provider:
        local, imported = separate(targets)
        first, second = separate(statements)
        program.provider.audit(imported, second, "Provider.Code")
        program.audit(local, first)
        return
    rules = {name: fn for name, fn in targets.items() if name.startswith(KEEPS)}
    for name, fn in rules.items():
        if statements[name] != machine_promise.kept_statement(program, fn):
            raise ValueError(f"{name} must prove the rule in the interface")
    program.audit({k: v for k, v in targets.items() if k not in rules},
                  {k: v for k, v in statements.items() if k not in rules})


def agree(proofs):
    """Every rule a caller assumed is the one its library proved, byte for byte."""
    offers = {}
    for proof in proofs:
        for unit, digest in proof.get("offers", {}).items():
            if offers.setdefault(unit, digest) != digest:
                raise ValueError(f"two different interfaces for {unit}")
    for proof in proofs:
        for unit, digest in proof.get("relies", {}).items():
            if offers.get(unit) != digest:
                raise ValueError(f"the proof of {unit} does not establish the interface its callers use")
