"""The functions a proof can name and the obligations on those functions."""
from pathlib import Path

from diagnostics import Issue
import data_domain
import machine_contract
import machine_types
import machine_pool
import parallel_runtime


def unit(file):
    """The name OCaml gives the compilation unit of this file."""
    stem = Path(file).stem
    return stem[0].upper() + stem[1:]


def shape(d):
    # Compare structural types up to renaming, ignoring source locations,
    # UIDs and attributes. A valid OCaml signature can specialize a type.
    # Until we translate that coercion, the proof must use the exact type.
    if d["kind"] == "function":
        return d["arity"], d["inputs"], d["output"], d.get("scheduleLabels")
    fields = [label["name"] for label in d.get("labels", ())]
    return d["arity"], fields, [(c["name"], c["fields"]) for c in d["constructors"]]


def declarations(file, report):
    """Bind names in the effective interface without changing the captured CMT."""
    checked = (machine_pool.prepare(file, d) for d in visible(file, report))
    body = list(machine_contract.bind(file, checked))
    return body if machine_types.uses(body) else data_domain.prepare(file, body)


def visible(file, report):
    body = report["declarations"]
    if "signature" not in report:
        return body
    interface = Path(file).with_suffix(".mli").name
    items = report["signature"]["declarations"]
    public = {}
    for d in items:
        key = d["kind"], d["name"]
        if key in public:
            raise Issue(interface, d["span"], "V201", "unsupported", "duplicate declaration")
        public[key] = d

    result = []
    for d in body:
        spec = public.pop((d["kind"], d["name"]), None)
        if spec is None:
            if d.get("check"):
                raise Issue(file, d["check"], "V201", "unsupported",
                            "export a property in the signature before requesting a check")
            result.append(dict(d, public=False))
            continue
        if shape(spec) != shape(d):
            raise Issue(interface, spec["span"], "V201", "unsupported",
                        f"expected the full implementation type of {d['name']} without specialization")
        d = machine_contract.interface(file, d, interface, spec)
        if spec.get("check"):
            d = dict(d, check=spec["check"], check_file=interface)
        result.append(d)
    if public:
        if "selection" in report:
            spec = next(iter(public.values()))
            raise Issue(interface, spec["span"], "V201", "unsupported",
                        f"include {spec['name']} in the selection before exporting it")
        raise ValueError("signature declaration without an implementation")
    return result


def callbacks(declarations):
    """Conditions on callers outside the translated module, by argument position."""
    result = {}
    for d in declarations:
        if not d.get("public", True):
            continue
        positions = [i for i, ty in enumerate(d.get("inputs", ()), start=1) if ty[0] == "arrow"]
        if positions:
            result[d["name"]] = dict(positions=positions, requires=["pure", "total", "deterministic"])
    return result


def data_conditions(declarations):
    result = {}
    if args := callbacks(declarations):
        result["callbacks"] = args
    sites = {d["name"]: d["sites"] for d in declarations if "sites" in d}
    if sites:
        result["callSites"] = sites
    if rules := machine_contract.summary(declarations):
        result["contracts"] = rules
    return result


def selections(report):
    """Attach the omissions from each actual compilation unit to the result."""
    units = [report]
    units.extend(report.get("libraries", ()))
    scopes = {unit["unit"]: unit["selection"] for unit in units if "selection" in unit}
    result = dict(selections=scopes) if scopes else {}
    if "selection" in report and "parallel" in report:
        result["linkRuntime"] = parallel_runtime.linked(report)
    return result


def show_selections(result, prefix="", stream=None):
    if runtime := result.get("linkRuntime"):
        print(prefix + "Native dependencies of the whole file: " + ", ".join(runtime), file=stream)
    for name, scope in result.get("selections", {}).items():
        chosen = ", ".join(item["name"] for item in scope["roots"])
        included = ", ".join(scope["included"])
        print(f"{prefix}{name} selects {chosen}. Checked source includes {included}.", file=stream)
        for entry in scope.get("exports", ()):
            status = "included" if entry["included"] else "outside the proof"
            print(f"{prefix}  Export {entry['name']} at interface line {entry['span'][0][0]} is {status}.",
                  file=stream)
        for item in scope["outside"]:
            what = item["name"] or item["kind"]
            print(f"{prefix}  {what} at line {item['span'][0][0]} is outside the proof.", file=stream)


def conditions(proof):
    kinds = ("contracts", "dependency", "libraries", "assumes", "offers", "relies", "callbacks", "callSites", "groups",
             "traversals", "folds", "searches", "entryPoints", "parallel", "assertions", "selections", "linkRuntime")
    return {key: proof[key] for key in kinds if key in proof}


def required(file, report):
    for item in report.get("signature", {}).get("declarations", []):
        if item.get("law"):
            name = "law_" + item["name"]
            yield name, Issue(Path(file).with_suffix(".mli"), item["law"], "V301", "contract",
                              f"the signature requires {name} in {file}")


def imports(node):
    if isinstance(node, dict):
        if node.get("op") == "import":
            yield node
        for item in node.values():
            yield from imports(item)
    elif isinstance(node, list):
        for item in node:
            yield from imports(item)


def library(report):
    """The other half of a data pair."""
    found, = report["libraries"]
    return found


def bindings(file, caller, provider):
    """Resolve the caller's actual external paths against this one signature.

    The compiler assigned each value its UID in the provider's .cmti. The
    implementation has different, private IDs. Never match on spelling alone.
    """
    unit, signature = provider["unit"], provider["signature"]
    if (caller["imports"].get(unit) != signature["digest"]
            or caller["interfaces"].get(unit) != signature["interfaces"][unit]
            or caller["compiler"] != provider["compiler"]):
        raise ValueError(f"{caller['unit']} must import the checked {unit} interface")
    functions = {d["name"]: d for d in signature["declarations"] if d["kind"] == "function"}
    for call in imports(caller["declarations"]):
        if call["unit"] != unit:
            continue
        name = call["name"]
        spec = functions.get(name)
        if spec is None and any(entry["name"] == name and not entry["included"]
                                for entry in provider.get("selection", {}).get("exports", ())):
            raise Issue(file, call["span"], "V301", "contract",
                        f"{unit}.{name} is exported but outside the proof. Include it in {unit} before calling it")
        if not spec or call["uid"] != spec["uid"]:
            raise Issue(file, call["span"], "V301", "contract",
                        f"no matching declaration for {unit}.{name} in the verified interface")
        yield spec, call


def operations(file, caller, provider, *, machine=False):
    unit = provider["unit"]
    used = set()
    for spec, call in bindings(file, caller, provider):
        name = spec["name"]
        if machine:
            from machine_types import instance
            if instance(spec, [x["type"] for x in call["args"]], call["type"]) is None:
                raise Issue(file, call["span"], "V201", "unsupported",
                            f"expected a full, consistently typed call to {unit}.{name}")
        elif (spec["arity"] or spec["inputs"] != [x["type"] for x in call["args"]]
              or spec["output"] != call["type"]):
            raise Issue(file, call["span"], "V201", "unsupported",
                        f"expected a full call to a monomorphic {unit}.{name}")
        used.add(name)
    if not used and "selection" not in caller:
        raise ValueError(f"no checked calls to {unit}")
    return [d for d in provider["signature"]["declarations"]
            if d["kind"] == "function" and d["name"] in used]
