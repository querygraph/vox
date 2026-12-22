"""Prove that a function carries its contract to an arbitrary caller.

The proof has the shape of the function's body. Lawful contains one
rule per operation, so there is no search and no arithmetic here.
"""
from lower import app, parameters, specialize
import lower
from machine import expression
import machine_contract
from machine_ir import slot
from machine_types import HI, LO, render

VALUES = {"int", "bool", "var", "min_int", "max_int"}
BOUNDED = {"inc", "dec", "wrapInc", "wrapDec", "add", "sub", "wrapAdd", "wrapSub"}
RULES = {op: op for op in (*BOUNDED, "choose", "less", "atMost", "equal", "size", "read")}
RULES["assert"] = "require"


class Unsupported(ValueError):
    """The body uses an operation that has no rule."""


def name(function):
    return "law₀" + function


def rule(label, operands, laws=()):
    return app("Lawful." + label, [*operands, *laws])


def law(e):
    """Name every operand. Inference can't see through a predicate transformer."""
    op = e.op
    if op in VALUES:
        return rule("value", [expression(e).removeprefix("(Machine.value ").removesuffix(")")])
    if op == "bind":
        value, body = e.args
        x = slot(e.source["pattern"])
        return sequence(value, x, expression(body), law(body))
    if op == "call":
        return call(e)
    if op == "unreachable":
        return f"(Lawful.stop {{A = {render(e.source['type'])}}})"
    if op not in RULES:
        raise Unsupported(op)
    limits = [LO, HI] if op in BOUNDED else []
    return rule(RULES[op], [*limits, *map(expression, e.args)], map(law, e.args))


def sequence(value, x, body, proof):
    return rule("bind", [expression(value), f"(λ {x}. {body})"], [law(value), f"(λ {x}. {proof})"])


def call(e):
    if e.imported:
        raise Unsupported("import")
    xs = [lower.indexed("a", i) for i in range(len(e.args))]

    def invoke(function, types):
        args = [LO, HI, *xs]
        return (app(specialize(function, map(render, types)), args),
                app(specialize(name(function), map(render, types)), args))

    term, proof = invoke(e.atom, e.types)
    if e.requires:
        types = machine_contract.application(e.guard[0], [a["type"] for a in e.source["args"]])
        test, known = invoke(e.requires, types)
        term, proof = app("Contract.require", [test, term]), rule("require", [test, term], [known, proof])
    for x, value in reversed(list(zip(xs, e.args))):
        term, proof = f"(Machine.bind {expression(value)} (λ {x}. {term}))", sequence(value, x, term, proof)
    return proof


def theorem(d, body):
    """State the law for every input, inside or outside the precondition."""
    params = [slot(p) if p["op"] == "bind" else lower.indexed("z", i) for i, p in enumerate(d["params"])]
    types = [f"{{{a} : Type 0}}" for a in parameters(d)]
    binders = [f"({x} : {t})" for x, t in zip([LO, HI, *params], ["ℤ", "ℤ", *map(render, d["inputs"])])]
    values = " ".join([LO, HI, *params])
    result = f"Lawful.Law ({specialize(d['name'], parameters(d))} {values})"
    label = name(d["name"])
    return (f"pub {label} : " + " → ".join([*types, *binders, result]) +
            f"\n{specialize(label, parameters(d))} {values} = {law(body)}")
