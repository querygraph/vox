"""Produce a predicate transformer for the captured native module.

The bounds are variables. A safety proof will apply to any target
satisfying the displayed ordering, including the recorded target.
"""
from functools import cached_property
from pathlib import Path

import lower
import machine_contract
import machine_digits as digits
import machine_parallel as parallel
import machine_pool
import machine_promise as promise
import machine_records
from machine_goal import Goal
from data_patterns import direct
from data_shapes import terms
from machine_ir import BINARY, Reader, scale, slot, visit
from machine_proof import Solver
from machine_search import Search
from machine_types import HI, LO, ZERO, array, claim, option, render, target, uses
import module_api
import user_program

RESERVED = lower.RESERVED.difference(("some", "none"))
LIBRARY = Path(__file__).with_name("machine.in")
HEADER = """pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl"""


def multiply(impl, operand, factor, swapped):
    # These names scope only over the generated body. Bind the
    # original argument once, then bind each checked addition.
    x = lower.indexed("m", 0)
    bindings = [(x, operand)]

    def step(op, a, b):
        name = lower.indexed("m", len(bindings))
        bindings.append((name, f"({impl}.checked {LO} {HI} (Machine.{op} {a} {b}))"))
        return name

    z = scale(x, ZERO, factor, step)
    y = digits.literal(factor)
    a, b = (y, x) if swapped else (x, y)
    term = f"({impl}.expect (Product.Exact {a} {b} {z}) {z})"
    for name, value in reversed(bindings):
        term = f"({impl}.bind {value} (λ {name}. {term}))"
    return term


def expression(e, impl="Machine", position=None):
    op = e.op
    if op == "int":
        v = digits.literal(e.atom)
    elif op == "bool":
        v = "true" if e.atom else "false"
    elif op == "var":
        v = lower.indexed("x", e.atom)
    elif op in ("min_int", "max_int"):
        v = LO if op == "min_int" else HI
    else:
        args = [expression(arg, impl, position) for arg in e.args]
        if op == "divide":
            return lower.app("Quotient.run" if impl == "Checked" else "Quotient.divide", args)
        if op == "scale":
            return multiply(impl, args[0], *e.atom)
        if op == "record":
            return machine_records.construct(e, args, impl)
        if op == "field":
            getter = machine_records.projection(e.source["family"], e.atom)
            return f"({impl}.bind {args[0]} (λ v₀. {impl}.value ({getter} v₀)))"
        if op == "read" and option(e.source["type"]):
            read = lower.app(impl + ".read", args)
            view = "(Choice.observe u₀)"
            if impl == "Checked":
                # Show the worker has exactly this cell as its answer.
                view = ("(Choice.observe u₀, λ _ _. (u₀, λ p. "
                        "(Choice.get u₀ p, Choice.put u₀ p)))")
            return f"({impl}.bind {read} (λ u₀. {view}))"
        if op == "option":
            if not args:
                return f"({impl}.value (Choice.absent {render(e.source['type'][2])}))"
            return f"({impl}.bind {args[0]} (λ u₀. {impl}.value (some₀ u₀)))"
        if op == "otherwise":
            return "otherwise₀"
        if op == "match":
            x = slot(e.atom)
            value = f"({impl}.bind {args[0]} (λ u₀. Choice.branch u₀ {args[1]} (λ {x}. {args[2]})))"
            if len(args) == 4:
                return f"(Choice.share {args[3]} (λ otherwise₀. {value}))"
            return value
        if op == "failure":
            return parallel.failure(position, e.atom)
        if op == "success":
            return lower.app("Parallel.success", args)
        if op == "bind":
            x = slot(e.source["pattern"])
            return f"({impl}.bind {args[0]} (λ {x}. {args[1]}))"
        if op in ("assert", "unreachable"):
            gate = "Contract" if impl == "Machine" else "Checked"
            if op == "unreachable":
                return f"({gate}.stop {{A = {render(e.source['type'])}}})"
            return lower.app(gate + ".require", args)
        if op == "call":
            xs = [lower.indexed("a", i) for i in range(len(args))]
            def invoke(fn, types):
                name = fn["name"]
                label = name if impl == "Machine" else parallel.run(name)
                if e.library:
                    if promise.promised(fn):
                        # The caller received this function as an argument.
                        term = lower.app(promise.of(e.library.unit, fn).value, [*map(render, types), LO, HI, *xs])
                        return term + ".0" if impl == "Machine" else term
                    label = promise.module(e.library.unit) + "." + label
                elif e.imported:
                    label = "Provider.Code." + label
                given = promise.values(fn.get("given", ()))
                return lower.app(lower.specialize(label, map(render, types)), [*given, LO, HI, *xs])

            term = invoke(e.callee[0], e.types)
            if e.requires:
                gate = "Contract" if impl == "Machine" else "Checked"
                # Infer the guard's instance independently. Its type
                # parameters need not match the callee's or its arity.
                types = machine_contract.application(e.guard[0], [a["type"] for a in e.source["args"]])
                if types is None:
                    raise ValueError(f"inconsistent precondition for {e.atom}")
                check = invoke(e.guard[0], types)
                term = f"({gate}.require {check} {term})"
            for x, a in reversed(list(zip(xs, args))):
                term = f"({impl}.bind {a} (λ {x}. {term}))"
            return term
        if op in ("inc", "dec", "wrapInc", "wrapDec") or op in BINARY:
            args = [LO, HI, *args]
        return lower.app(impl + "." + op, args)
    return f"({impl}.value {v})"


def function(d, body, checked, *, expose=False, shared=False):
    # A rule in an interface can use a private helper of the library.
    access = "pub " if shared or d.get("public", True) else ""
    given = promise.functions(d.get("given", ()))
    types = [*(f"{{{a} : Type 0}}" for a in lower.parameters(d)), *(f"({x} : {ty})" for x, ty in given)]
    args = " → ".join([*types, "ℤ", "ℤ", *map(render, d["inputs"])])
    params = [slot(p) if p["op"] == "bind" else lower.indexed("z", i)
              for i, p in enumerate(d["params"])]
    if body.op == "entry":
        plan = body.atom.plan(params)
    params = " ".join([*(x for x, _ in given), LO, HI, *params])
    name = d["name"]

    def define(label, ty, value, visibility=access):
        head = lower.specialize(label, lower.parameters(d))
        return (f"abbrev {visibility}{label} : {args} → {ty}\n"
                f"{head} {params} =\n  {value}")

    if body.op == "entry":
        return define(name, body.atom.plan_type + " " + render(d["output"][2][2]), plan)
    if body.op == "search":
        ty = Search(body.source["operation"]).plan_type(d["output"])
        return define(name, ty, parallel.plan(body, expression))
    if body.op == "fold":
        source, seed, step = body.args
        i = slot(body.source["index"])
        x = slot(body.source["accumulator"])
        length = lower.indexed("x", source.atom) + ".0"
        plan = lower.product([length, expression(seed, "Checked"),
                              f"(λ {i} {x}. {expression(step, 'Checked')})"])
        return define(name, "Fold.Plan", plan)
    if body.op == "init":
        if body.source["op"] == "tabulate":
            plan = "Direct.Plan "
        else:
            plan = "Parallel.Request " if machine_pool.configured(body.source) else "Parallel.Plan "
        return define(name, plan + render(d["output"][2]),
                      parallel.plan(body, expression))
    result = render(d["output"])
    if not checked:
        return define(name, "Machine.Calc " + result, expression(body))

    # Keep the ordinary helper's public type stable when the first
    # parallel call is added. Its implementation also supplies a
    # unique result for use by the scheduler.
    helper = parallel.run(name)
    program = define(helper, "Checked.Program " + result, expression(body, "Checked"),
                     access if expose else "")
    invoked = lower.specialize(helper, lower.parameters(d))
    return program + "\n\n" + define(name, "Machine.Calc " + result, f"({invoked} {params}).0")


def references(bodies):
    """Load just the comparison rules used by the captured definitions."""
    def rules(name, calls):
        text = LIBRARY.with_name(name).read_text()
        if not any(map(machine_pool.configured, calls)):
            text = text.partition("  -- Caller-supplied job")[0].rstrip() + "\n"
        return text

    workers = [b for b in bodies if b["op"] == "init"]
    ranges = [b for b in bodies if "ranges" in b]
    serial = any("storage" in b and "ranges" not in b for b in bodies)
    imports = []
    fragments = [LIBRARY.with_name("reference.in").read_text()]
    if workers or ranges:
        imports.append("use vox.Code.Parallel\n")
    if workers:
        imports.append("from std.Nat use ◌<◌\n")
        fragments.append(rules("reference_parallel.in", workers))
    if serial or ranges:
        imports.append("from std.Int use pred_ℤ\n")
    if serial:
        imports.append("use vox.Code.Fill\n")
        fragments.append(LIBRARY.with_name("reference_fill.in").read_text())
    if ranges:
        fragments.append(rules("reference_slices.in", ranges))
    return ("".join(imports) + "\n".join(fragments)).encode()


class Module:
    def __init__(self, file, report, declarations, *, provider=None, for_workers=False, libraries=None, offered=False):
        self.file = file
        self.unit = module_api.unit(file)
        self.provider = provider
        self.libraries = libraries or {}
        self.report = report
        self.units = {}
        self.for_workers = for_workers or offered
        # Machine arithmetic comes with a rule. A library without any
        # shows its definitions and needs no proof of its own here.
        self.offered = offered and uses(declarations)
        if offered and not self.offered:
            declarations = [dict(d, shown=True) for d in declarations]
        # Digests of the interfaces proved and assumed, filled in by the proof.
        self.offers, self.relies = ({}, {}) if offered or self.libraries else (None, None)
        self.completed = {}
        self.target = target(report)
        reader = Reader(file, self.target, provider, self.libraries)
        self.functions = reader.functions
        # Use the same name rules as a pure algebraic module. Reserve
        # every generated declaration before reading the first body.
        seen = {claim(d).split(".")[1] for d in declarations if d["kind"] == "function"}
        seen.update("finish_" + d["name"] for d in declarations if d.get("body", {}).get("op") in ("init", "tabulate", "fold", "search"))
        for d in declarations:
            lower.declare(d, seen, reader.error, reserved=RESERVED)
            d = direct(d)
            body = reader.function(d)
            if body.op == "init":
                d = dict(d, task=parallel.call(d, body))
            if body.op == "entry":
                d = dict(d, entry=body.atom)
            self.functions[d["name"]] = self.assuming(d, body), body
            if self.offered and promise.promised(d):
                reader.linear.add(d["name"])
        self.wraps = reader.wraps
        self.scheduler = parallel.claims(reader.sites)
        self.extra = parallel.contract(self.functions, self.scheduler)
        self.support = {"Code/Machine.antt": LIBRARY.read_bytes()}
        self.contracts = machine_contract.summary(declarations)
        if self.contracts:
            self.extra["contracts"] = self.contracts
        self.assertions = {}
        for name, (d, _) in self.functions.items():
            sites = [e["check"] for e in terms(d["body"]) if e["op"] in ("assert", "unreachable")]
            if sites:
                self.assertions[name] = sites
        if self.assertions:
            self.extra["assertions"] = self.assertions
        surfaces = [lib.surface for lib in self.libraries.values()]
        if reader.checked_get or self.assertions or self.contracts:
            self.support["Code/Contract.antt"] = LIBRARY.with_name("contract.in").read_bytes()
        self.options = any(s.any(lambda x: x.options) for s in surfaces) or any(
            any(option(t[2] if array(t) else t) for t in d["inputs"])
            or any(node.op in ("option", "match") for node in visit(body))
            for d, body in self.functions.values())
        if self.options:
            self.support["Code/Choice.antt"] = LIBRARY.with_name("choice.in").read_bytes()
        self.linear = reader.linear
        self.literals = reader.literals
        self.products = any(s.any(lambda x: x.products) for s in surfaces) or any(
            node.op == "scale" for _, body in self.functions.values() for node in visit(body))
        # Interfaces state their limits with the digits of this program.
        self.numbers = bool(self.linear) or any(s.any(lambda x: x.numbers) for s in surfaces)
        if self.numbers:
            for surface in surfaces:
                self.literals.update(surface.literals)
            self.support["Code/Digits.antt"] = digits.library(self.target, self.literals)
            self.support["Code/Linear.antt"] = LIBRARY.with_name("linear.in").read_bytes()
            if self.products:
                self.support["Code/Product.antt"] = LIBRARY.with_name("product.in").read_bytes()
        admissions = any(e.op == "entry" and e.atom.parallel for _, e in self.functions.values())
        self.parallel = parallel.support(file, report, reader.sites, admissions=admissions)
        if (any(s.any(lambda x: x.quotients) for s in surfaces)
                or any(e.op == "divide" for _, body in self.functions.values() for e in visit(body))):
            self.support["Code/Quotient.antt"] = LIBRARY.with_name("quotient.in").read_bytes()
        self.checked = bool(self.parallel or self.libraries) or self.for_workers or any(
            section in self.extra for section in ("traversals", "folds", "searches"))
        if offered or self.libraries:
            self.support["Code/Promise.antt"] = LIBRARY.with_name("promise.in").read_bytes()
            self.support["Code/Contract.antt"] = LIBRARY.with_name("contract.in").read_bytes()
        if "searches" in self.extra:
            modules = {Search(c["operation"]).library for c in self.extra["searches"]["calls"].values()}
            for name in ("Search", "Found", "Decision"):
                if name == "Search" or name in modules:
                    self.support[f"Code/{name}.antt"] = LIBRARY.with_name(name.lower() + ".in").read_bytes()
        if any(d.get("requires", {}).get("universal") for d, _ in self.functions.values()):
            self.support["Code/Guard.antt"] = LIBRARY.with_name("guard.in").read_bytes()
        entries = {name: e.atom.describe() for name, (_, e) in self.functions.items() if e.op == "entry"}
        if entries:
            self.extra["entryPoints"] = entries
            self.support["Code/Entry.antt"] = LIBRARY.with_name("entry.in").read_bytes()
        if "folds" in self.extra:
            self.support["Code/Fold.antt"] = LIBRARY.with_name("fold.in").read_bytes()
        if any("cell" in d["body"] or "step" in d for d, _ in self.functions.values()):
            self.support["Code/Iteration.antt"] = LIBRARY.with_name("iteration.in").read_bytes()
        slices = self.scheduler is parallel.RANGES
        if any("storage" in d["body"] and "ranges" not in d["body"] for d, _ in self.functions.values()):
            self.support["Code/Fill.antt"] = LIBRARY.with_name("fill.in").read_bytes()
        if slices or "Code/Iteration.antt" in self.support or "Code/Fill.antt" in self.support:
            self.support["Code/Interval.antt"] = LIBRARY.with_name("interval.in").read_bytes()
        if slices or "traversals" in self.extra or "searches" in self.extra:
            self.support["Code/Direct.antt"] = LIBRARY.with_name("direct.in").read_bytes()
        comparisons = [d["body"] for d, _ in self.functions.values() if "same_as" in d]
        if comparisons or any("first" in d or "test" in d for d, _ in self.functions.values()):
            self.support["Code/Reference.antt"] = references(comparisons)
        if (self.checked or "Code/Quotient.antt" in self.support) and not self.parallel:
            self.support["Code/Checked.antt"] = LIBRARY.with_name("checked.in").read_bytes()
        self.support.update(self.parallel)
        self.automatic = {claim(d): name for name, (d, _) in self.functions.items()}

    def assuming(self, d, body):
        """Record the promises used by a function, then by its statement."""
        if not self.libraries:
            return d
        clauses = {key: dict(d[key], given=self.functions[d[key]["name"]][0]["given"])
                   for key in machine_contract.KEYS if key in d}
        given = promise.needed(body)
        if "entry" in d:
            given = promise.merge(*(fn["given"] for fn in (d["entry"].validator, d["entry"].worker)))
        context = promise.merge(given, *(c["given"] for c in clauses.values()))
        if "entry" in d:
            context = promise.merge(context, d["entry"].worker["context"])
        return dict(d, **clauses, given=given, context=context)

    def settle(self, budget, manual=()):
        """Find the contract proofs of a library without publishing them."""
        solver = Solver(self, budget)
        for name in self.functions:
            if name not in manual:
                solver.theorem(name)
        self.completed = solver.completed

    def contract(self, name):
        """State the same premises whether Vox or the author proved the contract."""
        goal = Goal(self.functions[name][0], self.target)
        for x in digits.NAMES:
            if x in goal.anchors:
                goal.limit(x)
        return goal

    @cached_property
    def surface(self):
        return promise.Surface(self)

    def evidence(self, name, goal, manual):
        """Apply the proof of a contract to the premises of its rule."""
        d, _ = self.functions[name]
        if name in manual:
            return lower.app("proof_" + name, [*goal.parameters, *goal.binders])
        found = self.completed[name]
        if found.required:
            raise ValueError("an offered contract must state the exact limits")
        terms = {found.limits[x]: goal.limits[x] for x in found.limits}
        head = lower.specialize("Code." + found.name, found.parameters)
        return lower.app(head, [terms.get(x, x) for x in found.binders])

    def mapped_imports(self, equations="", imported=()):
        types = [render(t) for d, _ in self.functions.values()
                 if "mapping" in d for t in [*d["inputs"], d["output"]]]
        if not types:
            return ""
        names = {"Bool", "ℤ", *imported}
        if self.options:
            names.update(lower.IMPORTS["Option"])
        return lower.prelude(" ".join([equations, *types]), names)

    def code(self, data=None):
        header = HEADER
        if any(machine_records.get(d.get("layouts", {}), t[2])
               for d, _ in self.functions.values() for t in d["inputs"] if array(t)):
            header += ", ap as ap₀"
        if self.provider:
            header += "\nuse vox.Provider"
        # A call can also depend on a rule from further down.
        assumed = {p.unit for d, _ in self.functions.values() for p in d.get("context", ())}
        for lib in promise.reachable(self.libraries.values()):
            if lib.unit in self.libraries or lib.unit in assumed:
                header += f"\nuse vox.Interface.{promise.module(lib.unit)}"
        if "Code/Contract.antt" in self.support:
            header += "\npub mod Contract"
            for line in machine_contract.describe(self.contracts):
                header += "\n-- " + line
        if "Code/Quotient.antt" in self.support:
            header += "\npub mod Quotient"
        if self.options:
            header += "\npub mod Choice\nfrom std.Option use Option, none as none₀, some as some₀"
        if self.numbers:
            header += "\npub mod Linear\npub mod Digits"
            if self.products:
                header += "\npub mod Product"
        if "Code/Fold.antt" in self.support:
            header += "\npub mod Fold"
        for name in ("Interval", "Iteration", "Direct", "Fill", "Search", "Found", "Decision", "Guard", "Entry", "Promise"):
            if f"Code/{name}.antt" in self.support:
                header += f"\npub mod {name}"
        if "Code/Reference.antt" in self.support:
            header += "\npub mod Reference"
        if self.parallel:
            header += "\n" + parallel.IMPORTS
        elif self.numbers:
            header += "\nfrom std.Nat use suc as suc₀"
        if not self.parallel and "Code/Checked.antt" in self.support:
            header += "\npub mod Checked"
        if not data and self.parallel:
            # A provider's imports do not bring standard data types into this module.
            extra = self.mapped_imports()
            if extra:
                header = extra + "\n" + header
        if data:
            # All standard imports must precede declarations in either group.
            imports, equations = data
            header = "\n".join(filter(None, (imports, header))) + "\n\n" + equations
        functions = (function(d, body, self.checked, expose=self.for_workers)
                     for d, body in self.functions.values())
        return "\n\n".join([header, *functions]) + "\n"

    def goal(self, name):
        d, _ = self.functions[name]
        if not d.get("public", True):
            raise ValueError(f"the proof must name an exported function, got {name}")
        goal = Goal(d, self.target)
        if name in self.linear:
            for key in digits.NAMES:
                if key in goal.anchors:
                    goal.limit(key)
        return goal.manual()

    def model(self):
        goals = {n: self.goal(n) for n, (d, _) in self.functions.items() if d.get("public", True)}
        return dict(**self.extra, target=self.target, wraps=self.wraps, code=self.code(), automatic=self.automatic.copy(),
                    goals=goals, support={p: data.decode() for p, data in self.support.items()})

    def written(self, targets):
        return {claim: self.goal(fn)["goal"] for claim, fn in targets.items() if claim.startswith("proof_")}

    def prove(self, text, budget, targets=None, *, data=None):
        targets = self.automatic if targets is None else targets
        solver = Solver(self, budget)
        proofs = [solver.theorem(fn) for key, fn in self.automatic.items() if key in targets]
        self.completed = solver.completed
        proofs.extend(self.written(targets).values())
        lib = user_program.main_module(text)
        for key, fn in targets.items():
            if key.startswith("lifted_"):
                helper, wrapper = solver.lift(fn)
                proofs.append(helper)
                lib += ("\n\n" + wrapper + "\n").encode()
        code = self.code(data) + "\n" + "\n\n".join(proofs) + "\n"
        return {"Lib.antt": lib,
                "Code.antt": code.encode(), **self.support}

    def audit(self, targets, statements, namespace="Code"):
        if self.parallel:
            parallel.audit(statements, self.scheduler)
            targets = {k: v for k, v in targets.items() if k not in self.scheduler}
        for name, function in self.automatic.items():
            choices = [name, "proof_" + function]
            d, _ = self.functions[function]
            if d["check"] and "mapping" in d and "proof_" + d["mapping"]["name"] in statements:
                choices.append("lifted_" + function)
            selected = [k for k in choices if k in targets]
            if len(selected) != 1 or targets[selected[0]] != function:
                raise ValueError(f"expected exactly one proof of {name}")
        for name, function in targets.items():
            end = user_program.conclusion(statements[name])
            if self.libraries and not name.startswith(("proof_", "lifted_")):
                # The goal of a handwritten proof is compared as a whole.
                d, _ = self.functions[function]
                promise.audit(name, statements[name], d["context"])
            if name in self.automatic:
                d, _ = self.functions[function]
                expected = Goal(d, self.target).expected
                if end != expected.replace('"vox.Code.', f'"vox.{namespace}.'):
                    raise ValueError(f"incorrect checked predicate for {function}")
            elif name.startswith(("proof_", "lifted_")):
                user_program.exact(name, function, statements[name], namespace)
            elif "task" in self.functions[function][0]:
                task = self.functions[function][0]["task"]
                shape = dict(dynamic=machine_pool.configured(task), direct="jobs" not in task,
                             fill="storage" in task, slices="ranges" in task)
                if not parallel.law(end, function, **shape):
                    expected = parallel.law_name(**shape)
                    raise ValueError(f"{name} must conclude {expected} on the compiled {function}")
            elif not end.startswith(f'"vox.{namespace}.{function}" '):
                raise ValueError(f"{name} must conclude a postcondition on the compiled {function}")
