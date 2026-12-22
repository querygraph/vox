"""Check two scalar implementations in distinct AnTT namespaces.

Each unit keeps its own generated definitions and companion. The
client's imports refer to operations of the actual selected provider.
A call unfolds that implementation and checks its stated domain.
This is a proof of a concrete pair, not the parametric data protocol.
"""
from pathlib import Path

from diagnostics import Issue
import data_link
import machine
import machine_types
import module_api
import module_parts
import user_program

PREFIX = "Provider."


def check_provider(name, report):
    if any(d.get("body", {}).get("op") in ("tabulate", "fold", "search") for d in report["declarations"]):
        raise Issue(name, report["declarations"][0]["span"], "V201", "unsupported",
                    "put the immutable array traversal in the client")
    if "parallel" in report:
        raise Issue(name, report["declarations"][0]["span"], "V201", "unsupported",
                    "put the parallel entry point in the client")


def read(project, report, body):
    file = project.file.name
    provider = None
    if project.provider:
        other = project.provider.name
        saved = report["provider"]
        definitions = module_api.declarations(other, saved)
        # Keep the abstract data protocol separate. Linked contracts
        # still refer to a concrete pair in the machine fragment.
        if not (machine_types.uses(body) or machine_types.uses(definitions)
                or any(k in d for d in (*body, *definitions) for k in machine_types.CONTRACT_KEYS)):
            return None
        check_provider(other, saved)
        if ("parallel" in report and not machine_types.uses(definitions)
                and not all(map(module_parts.scalar, [*body, *definitions]))):
            return data_link.maps(file, other, report, body, definitions)
        operations = module_api.operations(file, report, saved, machine=True)
        workers = "parallel" in report or any(d.get("body", {}).get("op") in ("tabulate", "fold", "search") for d in body)
        provider = machine.Module(other, saved, definitions, for_workers=workers)
        if machine_types.target(report) != provider.target:
            raise ValueError("provider and caller have different native targets")
    elif not machine_types.uses(body):
        return None

    if not provider:
        ordinary, data = module_parts.split(file, body)
        if data:
            return module_parts.Mixed(machine.Module(file, report, ordinary), data)
    client = machine.Module(file, report, body, provider=provider)
    if provider:
        sites = [{"name": d["name"], "uid": d["uid"]} for d in operations]
        client.extra["dependency"] = dict(file=other, unit=saved["unit"], operations=sites,
                                          contracts=provider.contracts, wraps=provider.wraps)
        if provider.assertions:
            client.extra["dependency"]["assertions"] = provider.assertions
    return client


def support(provider):
    # Only relocate our support modules, which refer to one another
    # by full name. Never rewrite an author's source or a proof log.
    return {"Provider/" + name: data.replace(b"vox.Code.", b"vox.Provider.Code.")
            for name, data in provider.support.items()}


def model(client, budget=4096, provider_manual=(), goals_only=False):
    result = client.model()
    dep = client.provider
    if isinstance(dep, data_link.Library):
        if goals_only:
            provider_manual = set(dep.automatic.values())
        result["providerCode"] = dep.code(budget, provider_manual)
        result["automatic"].update(prefix({k: v for k, v in dep.automatic.items() if v not in provider_manual}))
    elif dep:
        result["providerCode"] = dep.code()
        result["automatic"].update(prefix(dep.automatic))
        result["support"].update({k: v.decode() for k, v in support(dep).items()})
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
        return compiled, targets, text

    modules, targets = {}, {}
    if program.provider:
        other = program.provider
        compiled, claims, text = unit(other, report["provider"])
        modules.update(support(other))
        modules["Provider.antt"] = (compiled["Lib.antt"] if isinstance(other, data_link.Library)
                                    else b"pub mod Code\n" + (text or b""))
        modules["Provider/Code.antt"] = compiled["Code.antt"]
        targets.update(prefix(claims))
    local, claims, _ = unit(program, report)
    if program.provider:
        local["Lib.antt"] = b"mod Provider\n" + local["Lib.antt"]
    return {**modules, **local}, {**targets, **claims}


def written(program, targets):
    local, imported = separate(targets)
    goals = program.written(local)
    if program.provider:
        goals.update(prefix(program.provider.written(imported)))
    return goals


def audit(program, targets, statements):
    if not program.provider:
        program.audit(targets, statements)
        return
    local, imported = separate(targets)
    first, second = separate(statements)
    program.provider.audit(imported, second, "Provider.Code")
    program.audit(local, first)
