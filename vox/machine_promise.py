"""What a library tells its callers, as an AnTT module of its own.

An interface repeats the definitions a caller may see. A function
with a result predicate is not one of them. The caller receives any
function of the same type and a proof that it keeps the promise.
"""
from dataclasses import dataclass
from functools import cached_property
import re

from lower import indexed, parameters, specialize
from machine_ir import visit
from machine_types import HI, LO, array, option, render, scalar


@dataclass(frozen=True)
class Promise:
    unit: str
    name: str
    # Its own rule can mention functions of libraries further down.
    given: tuple = ()

    @property
    def value(self):
        return f"given₀{self.unit}₀{self.name}"

    @property
    def proof(self):
        return f"kept₀{self.unit}₀{self.name}"

    def rule(self, function):
        return " ".join([f"{module(self.unit)}.Rule₀{self.name}", *values(self.given), function])


def module(unit):
    return "Of_" + unit


def path(unit):
    return f"Interface/{module(unit)}.antt"


def values(promises):
    return [p.value for p in promises]


def functions(promises):
    return [(p.value, f"{module(p.unit)}.Shape₀{p.name}") for p in promises]


def assumptions(promises):
    """Every function precedes the rules, which may mention several."""
    return [*functions(promises), *((p.proof, p.rule(p.value)) for p in promises)]


def opening(promises):
    """The premises printed by the kernels, before any input of the function."""
    def name(p, kind):
        return f'"vox.Interface.{module(p.unit)}.{kind}₀{p.name}"'
    parts = [*(f"({p.value} : {name(p, 'Shape')})" for p in promises),
             *(" ".join([name(p, "Rule"), *values(p.given), p.value]) for p in promises)]
    return "".join(part + " → " for part in parts)


def audit(name, statement, promises):
    """Accept exactly the promises of this program, in order and each only once."""
    # Every type has values here, so a type parameter assumes nothing.
    statement = re.sub(r"^(?:\([^\s()]+ : Type 0\) → )*", "", statement)
    start = opening(promises)
    if not statement.startswith(start):
        raise ValueError(f"{name} must assume exactly the promises of the libraries it calls")
    # The rest can mention what a caller sees, such as a predicate.
    # A rule or an unknown function is a promise.
    if re.search(r"\.(?:Shape|Rule)₀", statement[len(start):]):
        raise ValueError(f"{name} assumes an additional promise")


def kept_statement(library, name):
    d, _ = library.functions[name]
    subject = " ".join([f'"vox.Code.run₀_{name}"', *parameters(d), *values(d.get("given", ()))])
    if parameters(d):
        subject = f"λ {' '.join(parameters(d))}. {subject}"
    if parameters(d) or d.get("given"):
        subject = f"({subject})"
    own = of(library.unit, d)
    rule = f'"vox.Interface.{module(library.unit)}.Rule₀{name}"'
    return opening(d.get("context", ())) + " ".join([rule, *values(own.given), subject])


def merge(*groups):
    return tuple(dict.fromkeys(p for group in groups for p in group))


def promised(d):
    """Hide a body only when its rule can say everything a caller may use."""
    return (d["kind"] == "function" and d.get("public", True) and "ensures" in d and not d.get("shown")
            and d["body"]["op"] not in ("fold", "search", "init", "tabulate") and scalar(d["output"])
            and all(scalar(t[2] if array(t) else t) for t in d["inputs"]))


def importable(d):
    return (d["body"]["op"] not in ("fold", "search", "init", "tabulate")
            and not array(d["output"]) and "entry" not in d)


def of(unit, d):
    clauses = (d[key].get("given", ()) for key in ("requires", "ensures") if key in d)
    return Promise(unit, d["name"], merge(*clauses))


def needed(body):
    """The promises used by an expression, including those behind visible calls."""
    found = []
    for node in visit(body):
        if node.op == "call":
            for fn, _ in filter(None, (node.guard, node.callee)):
                own = (of(node.library.unit, fn),) if node.library and promised(fn) else ()
                found.append(merge(own[0].given, own) if own else fn.get("given", ()))
    return merge(*found)


def visible(library):
    """Start at the public names and the rules, then follow each visible call."""
    names, pending = set(), []
    for name, (d, _) in library.functions.items():
        if not d.get("public", True) or not importable(d):
            continue
        if promised(d):
            pending.extend(d[key]["name"] for key in ("requires", "ensures") if key in d)
        else:
            pending.append(name)
    while pending:
        name = pending.pop()
        if name in names:
            continue
        names.add(name)
        for node in visit(library.functions[name][1]):
            if node.op == "call" and not node.library:
                pending.extend(fn[0]["name"] for fn in (node.guard, node.callee) if fn)
    return names


class Surface:
    """Everything a caller can depend on. A private edit leaves all of it alone."""

    def __init__(self, library):
        self.library = library
        self.names = visible(library)
        self.promises = [d for d, _ in library.functions.values() if promised(d)]
        self.shown = [entry for name, entry in library.functions.items() if name in self.names]
        self.nodes = [node for _, body in self.shown for node in visit(body)]

    @cached_property
    def libraries(self):
        given = [p for d, _ in self.shown for p in d.get("given", ())]
        given.extend(p for d in self.promises for p in of("", d).given)
        units = {p.unit for p in given} | {n.library.unit for n in self.nodes if n.library}
        return {unit: lib for unit, lib in self.library.libraries.items() if unit in units}

    def any(self, test):
        return test(self) or any(lib.surface.any(test) for lib in self.libraries.values())

    @property
    def options(self):
        types = [t for d in [*self.promises, *(d for d, _ in self.shown)] for t in d["inputs"]]
        return (any(option(t[2] if array(t) else t) for t in types)
                or any(node.op in ("option", "match") for node in self.nodes))

    @property
    def products(self):
        return any(node.op == "scale" for node in self.nodes)

    @property
    def quotients(self):
        return any(node.op == "divide" for node in self.nodes)

    @property
    def numbers(self):
        # Every rule states the exact machine limits, whether or not
        # the current proof of the library needs them.
        return bool(self.promises) or any(d["name"] in self.library.linear for d, _ in self.shown)

    @property
    def literals(self):
        own = {node.atom for node in self.nodes if node.op == "int" and abs(node.atom) > 1}
        own.update(node.atom[0] for node in self.nodes if node.op == "scale")
        return own.union(*(lib.surface.literals for lib in self.libraries.values()))


def closure(libraries):
    """The interfaces needed to state these, in dependency order."""
    found = {}
    for lib in libraries:
        for other in closure(lib.surface.libraries.values()):
            found[other.unit] = other
        found[lib.unit] = lib
    return list(found.values())


def reachable(libraries):
    """The given libraries first, then those further down that their interfaces need."""
    direct = list(libraries)
    return [*direct, *(lib for lib in closure(direct) if lib not in direct)]


def shape(d):
    types = [f"({a} : Type 0)" for a in parameters(d)]
    args = " → ".join([*types, "ℤ", "ℤ", *map(render, d["inputs"])])
    name = d["name"]
    return f"abbrev pub Shape₀{name} : Type 1\nShape₀{name} =\n  {args} → Checked.Program {render(d['output'])}"


def rule(d, goal):
    """The premises are those of the library's own theorem about this function."""
    name = d["name"]
    given = of("", d).given
    types = [f"({a} : Type 0)" for a in parameters(d)]
    call = " ".join(["call₀", *parameters(d), LO, HI, *goal.arguments])
    pre = goal.guard or "(Machine.value true)"
    head = " → ".join([*(f"({x} : {ty})" for x, ty in functions(given)), f"Shape₀{name}", "Type 1"])
    body = " →\n  ".join([*types, *goal.premises, f"Promise.Kept {pre} {goal.safe} {goal.rule} ({call}).0"])
    return (f"abbrev pub Rule₀{name} : {head}\n"
            f"{' '.join(['Rule₀' + name, *values(given), 'call₀'])} =\n  {body}")


def interface(library, render_function):
    surface = library.surface
    parts = [render_function(d, body, True, expose=True, shared=True) for d, body in surface.shown]
    for d in surface.promises:
        parts.extend((shape(d), rule(d, library.contract(d["name"]))))
    return "\n\n".join(parts) + "\n"


def kept(library, name, manual):
    """Turn the library's proof of its contract into the rule its callers assume.

    This text follows the author's own proofs in Lib.antt, so it cannot
    import anything. The stated rule determines every type it leaves out.
    """
    d, _ = library.functions[name]
    goal = library.contract(name)
    outer = d.get("given", ())
    context = assumptions(d.get("context", ()))
    subject = " ".join([specialize("Code.run₀_" + name, parameters(d)), *values(outer)])
    for a in reversed(parameters(d)):
        subject = f"λ {a}. {subject}"
    # The interface is a sibling of Code, so qualify the types here.
    own = of(library.unit, d)
    claim = "Interface." + own.rule(f"({subject})")
    types = [f"({x} : Interface.{ty})" for x, ty in context]
    params = " ".join([*(x for x, _ in context), *parameters(d), *goal.binders[goal.context:]])

    def applied(label, *extra):
        return f"({' '.join([label, *extra])})"

    args = [LO, HI, *goal.arguments]
    def test(key, fallback):
        if key not in d:
            return fallback
        pred = d[key]
        return applied("Code.run₀_" + pred["name"], *values(pred.get("given", ())), *args)

    pre = test("requires", "Code.Promise.always")
    post = test("ensures", None)
    program = applied(specialize("Code.run₀_" + name, parameters(d)), *values(outer), *args)
    theorem = library.evidence(name, goal, manual)
    lhs = " ".join(["keeps_" + name, *([params] if params else [])])
    return (f"pub keeps_{name} : {' → '.join([*types, claim])}\n"
            f"{lhs} =\n  Code.Promise.keep {pre} {post} {program} {theorem}")


SUPPORT = ("Machine", "Checked", "Promise", "Quotient", "Choice", "Digits", "Product")
NAMES = [("std.Bool", ("Bool", "false", "true")),
         ("std.Int", ("ℤ", "pos as pos₀", "suc_ℤ", "pred_ℤ")),
         ("std.Nat", ("zero as zero₀", "suc as suc₀")),
         ("std.Path", ("◌≡◌", "refl")),
         ("std.Option", ("Option", "none as none₀", "some as some₀"))]


def header(library, text):
    """Import what the text uses. The kernels report every other import."""
    words = set(re.findall(r"[^\s(){}\[\],]+", text))
    prefixes = {word.split(".")[0] for word in words if "." in word}
    words |= {part for word in words for part in word.split(".")[:1]}
    lines = [f"use vox.Code.{name}" for name in SUPPORT if name in prefixes]
    lines.extend(f"use vox.Interface.{module(lib.unit)}" for lib in reachable(library.surface.libraries.values())
                 if module(lib.unit) in prefixes)
    for source, names in NAMES:
        used = [n for n in names if n.split()[-1].replace("◌", "") in words]
        if used:
            lines.append(f"from {source} use {', '.join(used)}")
    return "\n".join(lines)


def files(libraries, render_function):
    """One module per library. The text is the same for the library and every caller."""
    libraries = closure(libraries)
    if not libraries:
        return {}
    root = "".join(f"pub mod {module(lib.unit)}\n" for lib in libraries)
    result = {"Interface.antt": root.encode()}
    for lib in libraries:
        text = interface(lib, render_function)
        text = header(lib, text) + "\n\n" + text
        result[path(lib.unit)] = text.encode()
    return result
