"""Look for a small falsifying native call when the author requests --run.

This is a bounded search for examples. Its output never enters a proof,
a build or an editor request. Only call after lower.render has validated
the program and every identifier in it.
"""
from functools import cache
from itertools import islice, product

import data_records
import derive
from diagnostics import Issue


def specialize(ty, args):
    if ty[0] == "param":
        return args[ty[1]]
    return tuple(specialize(t, args) if isinstance(t, (list, tuple)) else t for t in ty)


def expression(unit, name, fields):
    if name == "::":
        x, xs = fields
        return f"({x} :: {xs})"
    if name is None:
        return "(" + ", ".join(fields) + ")"
    tag = name if name in ("None", "Some", "true", "false", "[]") else unit + "." + name
    if not fields:
        return tag
    value = fields[0] if len(fields) == 1 else "(" + ", ".join(fields) + ")"
    return f"({tag} {value})"


def calls(unit, declarations, limit=64):
    """Try smaller inputs first. Instantiate each free type variable at bool."""
    shapes = derive.families(declarations)
    records = {d["name"]: d for d in declarations if "labels" in d}

    @cache
    def values(ty, depth):
        if ty == ("data", "int"):
            return ["0", "(-1)", "1", "min_int", "max_int"]
        if ty[0] == "arrow":
            # Instantiate an abstract input only for a bounded native probe.
            domain, result = ty[1:]
            examples = ["(fun x -> x)"] if domain == result else []
            if domain == result == ("data", "bool"):
                examples.append("(fun x -> not x)")
            examples.extend("(fun _ -> " + x + ")" for x in values(result, depth))
            return examples[:limit]
        if ty[0] == "tuple":
            choices = [(None, ty[1:])]
            args = ()
        else:
            choices = shapes[ty[1]]
            args = ty[2:]
        out = []
        for tag, fields in choices:
            if fields and depth == 0:
                continue
            streams = [values(specialize(field, args), depth - 1) for field in fields]
            for group in islice(product(*streams), limit - len(out)):
                if ty[0] == "data" and ty[1] in records:
                    out.append(data_records.literal(unit, records[ty[1]], group))
                else:
                    out.append(expression(unit, tag, group))
            if len(out) == limit:
                break
        return out

    for d in derive.marked(declarations):
        if not d.get("public", True):
            continue
        args = (("data", "bool"),) * d["arity"]
        inputs = [specialize(ty, args) for ty in d["inputs"]]
        tried = set()
        for depth in range(4):
            if len(tried) == limit:
                break
            for row in product(*(values(ty, depth) for ty in inputs)):
                if row not in tried:
                    tried.add(row)
                    yield d, row
                    if len(tried) == limit:
                        break


def observations(unit, d, inputs, public):
    # A single direct test at the root of the synthesized guard is
    # unconditionally reached on this caller's admitted inputs. More
    # complicated paths need an AnTT proof, never an invented witness.
    test = d.get("gate", {}).get("body", {})
    if test.get("op") == "call" and test["name"] in public:
        slots = {p["slot"]: arg for p, arg in zip(d["params"], inputs) if p["op"] == "bind"}
        if all(a["op"] == "var" and a["slot"] in slots for a in test["args"]):
            caller = " ".join([unit + "." + d["name"], *inputs])
            actual = [slots[a["slot"]] for a in test["args"]]
            test_call = " ".join([unit + "." + test["name"], *actual])
            expr = f"(let _ = {caller} in {test_call})"
            if "requires" in d:
                pre = " ".join([unit + "." + d["requires"]["name"], *inputs])
                expr = f"not ({pre}) || {expr}"
            site, = d["sites"]
            yield expr, dict(kind="precondition", callee=site["name"], predicate=site["requires"]), site["span"]
    if derive.observes(d):
        yield derive.application(d, inputs, unit=unit + "."), dict(kind="property"), d["span"]


def search(file, unit, declarations, run):
    public = {d["name"] for d in declarations if d.get("public", True)}
    checks = []
    examples = []
    for d, inputs in calls(unit, declarations):
        for call, fault, span in observations(unit, d, inputs, public):
            checks.append(f'let () = if not ({call}) then (print_endline "{len(checks)}"; exit 0)')
            examples.append((d, call, inputs, fault, span))
    if not examples:
        return None
    checks.append('let () = print_endline "done"')
    output = run("\n".join(checks) + "\n")
    if output == ["done"]:
        return None
    if (len(output) != 1 or not output[0].isdecimal()
            or not 0 <= int(output[0]) < len(examples)):
        raise ValueError("unexpected native data probe output")
    d, call, inputs, fault, span = examples[int(output[0])]
    why = (f"{fault['callee']} requires {fault['predicate']}."
           if fault["kind"] == "precondition" else "The property requires true.")
    return Issue(file, span, "V110", "counterexample",
                 f"{call} returned false. {why}", function=d["name"], call=call,
                 inputs=list(inputs), fault=fault, native=dict(value=False))
