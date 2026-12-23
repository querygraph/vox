"""Check a parallel client against an actual pure data library.

The provider is a separate native compilation unit with its own
interface and companion. Its functions have no implicit integer
bounds. Give each imported family its qualified name in the caller.
"""
from diagnostics import Issue
import data_map
import derive
import lower
import machine
import machine_types
import module_api
import user_program


def qualify(ty, names):
    if ty[0] == "param":
        return ty
    if ty[0] == "data":
        return ["data", names.get(ty[1], ty[1]), *(qualify(t, names) for t in ty[2:])]
    return [ty[0], *(qualify(t, names) for t in ty[1:])]


class Library:
    # The client has no direct machine calls into the provider.
    options = parallel = products = False
    support = contracts = {}
    literals = ()

    def __init__(self, file, declarations, exports):
        self.file = file
        self.data = declarations
        self.automatic = derive.targets(declarations)
        self.conditions = module_api.data_conditions(declarations)
        self.properties = [d for d in declarations if d["name"] in exports and d.get("check")]

    def code(self, budget, manual):
        result = lower.render(self.file, self.data, budget, manual=manual).decode()
        for d in self.properties:
            if d["name"] not in manual:
                result += "\n" + lower.goal(d)["goal"] + "\n"
        return result

    def prove(self, text, budget, targets):
        manual = authored(targets)
        lib = b"pub mod Code\n" + (text or b"")
        for d in self.properties:
            # A marked worker can use either kind of element proof.
            # Both exports have the same precise, generated signature.
            name = d["name"]
            head = f"witness₀{name}"
            declaration = f"pub {head} : Code.Goal_{name}"
            if name in manual:
                equation = f"{head} = proof_{name}"
            else:
                types = lower.parameters(d)
                left = " ".join([head, *types])
                equation = f"{left} = " + lower.specialize("Code.check_" + name, types)
            lib += ("\n\n" + declaration + "\n" + equation + "\n").encode()
        return {"Lib.antt": lib, "Code.antt": self.code(budget, manual).encode()}

    def audit(self, targets, statements, namespace):
        user_program.audit(targets, statements, self.conditions, namespace=namespace)

    def written(self, targets):
        return lower.written(self.data, authored(targets))


def authored(targets):
    return {fn for key, fn in targets.items() if key.startswith("proof_")}


def imported(ty):
    if ty[0] == "data" and "." in ty[1]:
        yield ty
    if ty[0] != "param":
        for field in ty[2 if ty[0] == "data" else 1:]:
            yield from imported(field)


def maps(file, other, report, body, declarations):
    dep = module_api.library(report)
    if machine_types.target(report) != machine_types.target(dep):
        raise ValueError("provider and caller have different native targets")
    unit = dep["unit"]
    bindings = list(module_api.bindings(file, report, dep))
    exports = {spec["name"]: spec["uid"] for spec, _ in bindings}
    families = {d["name"]: unit + "." + d["name"]
                for d in dep["signature"]["declarations"] if d["kind"] != "function"}
    families_by_path = {families[d["name"]]: d["arity"]
                        for d in dep["signature"]["declarations"] if d["kind"] != "function"}
    operations = {d["name"]: d for d in declarations if d["kind"] == "function"}
    checked = []
    for d in body:
        name = data_map.candidate(d, operation="import")
        if not name:
            raise Issue(file, d["span"], "V201", "unsupported",
                        "use a direct parallel map of an operation in the data library")
        for ty in [*d["inputs"], d["output"]]:
            if any(families_by_path.get(t[1]) != len(t) - 2 for t in imported(ty)):
                raise Issue(file, d["span"], "V301", "contract",
                            f"expected an exported type of {unit} with its full arguments")
        fn = operations[name]
        shape = dict(fn, inputs=[qualify(t, families) for t in fn["inputs"]],
                     output=qualify(fn["output"], families))
        resolved = data_map.resolve(file, d, shape)
        site = resolved["mapping"]
        site.update(unit=unit, implementationUid=fn["uid"], uid=exports[name])
        checked.append(resolved)
    if len(bindings) != len(checked):
        raise ValueError("every library call must occur at a checked worker position")
    selected = {d["mapping"]["name"] for d in checked if d["check"]}
    provider = Library(other, declarations, selected)
    client = machine.Module(file, report, checked, provider=provider)
    sites = [dict(name=k, uid=v) for k, v in exports.items()]
    client.extra["dependency"] = dict(file=other, unit=unit, operations=sites,
                                      families=families, wraps=[], **provider.conditions)
    return client
