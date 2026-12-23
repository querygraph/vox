"""Use one AnTT module for data operations and checked machine code."""
import data_domain
import data_map
from data_shapes import terms
import derive
from diagnostics import Issue
import lower
import machine_records
import machine_types
import module_api
import user_program


scalar = machine_types.scalar_function


def split(file, body):
    """Connect declarations by calls, references and named predicates.

    This pass runs only on a unit already requiring the machine
    model. Preserve the existing translation of scalar modules.
    Never retry a failed proof under another interpretation.
    """
    if all(map(scalar, body)):
        return body, []
    neighbors = {d["name"]: set() for d in body if d["kind"] == "function"}
    native, crossing, earlier = set(), {}, {}
    for d in body:
        if d["kind"] != "function":
            if machine_types.needs_machine(d):
                raise Issue(file, d["span"], "V201", "unsupported",
                            "keep arrays out of data type declarations")
            continue
        name = d["name"]
        if machine_types.needs_machine(d):
            native.add(name)
        links = {e["name"] for e in terms(d) if e["op"] in ("call", "reference")}
        # A data map has its own typed read and application rule.
        # Omit just this edge and check it explicitly after grouping.
        f = data_map.candidate(d)
        if f in earlier and (not scalar(d) or not scalar(earlier[f])):
            crossing[name] = f
            links.remove(f)
        earlier[name] = d
        links.update(d[k]["name"] for k in machine_types.CONTRACT_KEYS if k in d)
        for other in links:
            neighbors[name].add(other)
            neighbors[other].add(name)
    pending = list(native)
    while pending:
        fresh = neighbors[pending.pop()] - native
        pending.extend(fresh)
        native.update(fresh)
    # A cell function performing arithmetic already has its own
    # checked definition. A direct call uses that definition, even
    # when its result is a record. Only cross into a pure group.
    crossing = {name: f for name, f in crossing.items() if f not in native}
    layouts = machine_records.layouts(body)
    checked, data = [], []
    for d in body:
        if d["kind"] != "function" or d["name"] not in native:
            data.append(d)
        elif d["name"] in crossing:
            checked.append(d)
        elif typed := machine_records.bind(d, layouts):
            checked.append(typed)
        elif scalar(d):
            checked.append(d)
        else:
            raise Issue(file, d["span"], "V201", "unsupported",
                        "keep recursive and algebraic functions independent of machine operations")
    machine_records.validate(file, checked)
    data = data_domain.prepare(file, data)
    operations = {d["name"]: d for d in data if d["kind"] == "function"}
    for i, d in enumerate(checked):
        if f := crossing.get(d["name"]):
            if f not in operations:
                raise Issue(file, d["span"], "V201", "unsupported",
                            "the mapped function must belong entirely to the data group")
            checked[i] = data_map.resolve(file, d, operations[f])
    return checked, data


class Mixed:
    """Share the namespace, case budget and proofs of mapped operations."""

    provider = offers = relies = None
    units = {}

    def __init__(self, native, data):
        self.native = native
        self.data = data
        self.file = native.file
        self.target = native.target
        self.wraps = native.wraps
        self.parallel = native.parallel
        self.scheduler = native.scheduler
        self.names = {d["name"] for d in data if d["kind"] == "function"}
        self.automatic = native.automatic | derive.targets(data)
        self.extra = dict(native.extra, groups=dict(machine=list(native.functions),
                                                   data=[d["name"] for d in data if d["kind"] == "function"]))
        conditions = module_api.data_conditions(data)
        if "contracts" in conditions:
            conditions["contracts"] = native.contracts | conditions["contracts"]
        self.extra.update(conditions)
        self.reserved = {*native.functions, "Machine", "Parallel", "Contract", "Checked", "Direct",
                         "Linear", "Digits", "Product", "Choice", "ℤ"}
        for claim, name in native.automatic.items():
            self.reserved.update((claim.removeprefix("Code."), "Goal_" + name))
        for d in derive.marked(data):
            for name in (derive.claim(d), "Goal_" + d["name"]):
                if name in self.reserved:
                    raise Issue(self.file, d["span"], "V201", "unsupported",
                                f"choose a different name for {name}, generated proof name in use")

    def selected(self, targets):
        local, data = {}, {}
        for claim, name in targets.items():
            if name in self.names and claim not in self.native.scheduler:
                data[claim] = name
            else:
                local[claim] = name
        return local, data

    def equations(self, budget, manual):
        imported = {"Bool", "true", "false", "refl", "◌≡◌", "ℤ", "pos₀", "zero₀"}
        if self.native.linear:
            imported.add("suc₀")
        if self.native.options:
            imported.update(lower.IMPORTS["Option"])
        if self.parallel:
            imported.update(("[]", "◌∷◌", "suc₀", "ℕ", "◌+◌"))
        imports, equations = lower.sections(self.file, self.data, budget, manual=manual,
                                             imported=imported, reserved=self.reserved)
        getters = list(machine_records.definitions(self.native.functions))
        equations = "\n\n".join([equations, *getters])
        # A generic function can specialize to a list only in its worker.
        return self.native.mapped_imports(equations, imported) or imports, equations

    def connected(self, targets, manual):
        return data_map.connected(self.native.functions, targets, manual)

    def model(self, budget, manual, goals_only):
        if goals_only:
            manual = set(derive.targets(self.data).values())
        model = self.native.model()
        model.update(self.extra)
        model["code"] = self.native.code(self.equations(budget, manual))
        if not goals_only:
            model["automatic"] = self.connected(model["automatic"], manual)
        model["goals"].update({d["name"]: lower.goal(d) for d in derive.marked(self.data)
                               if d.get("public", True)})
        model["written"] = lower.written(self.data, manual)
        model["automatic"].update({k: v for k, v in derive.targets(self.data).items() if v not in manual})
        return model

    def prove(self, text, budget, targets):
        local, _ = self.selected(targets)
        manual = user_program.manual((text or b"").decode())
        data = self.equations(budget, manual)
        return self.native.prove(text, budget, local, data=data)

    def written(self, targets):
        local, data = self.selected(targets)
        manual = {name for claim, name in data.items() if claim.startswith("proof_")}
        return self.native.written(local) | lower.written(self.data, manual)

    def audit(self, targets, statements):
        local, data = self.selected(targets)
        self.native.audit(local, statements)
        user_program.audit(data, statements, self.extra)
