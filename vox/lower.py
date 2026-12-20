"""Translate the resolved, pure fragment to ordinary AnTT data and equations.

There is no answer table. Each clause comes from one typed body. The
generated module is closed before the author's file imports it.
"""
import re
from textwrap import indent

import data_records
import derive
import machine_types
from diagnostics import Issue

IMPORTS = {
    "Bool": ("Bool", "false", "true", "cond", "not", "◌&&◌", "◌||◌"),
    "List": ("List", "[]", "◌∷◌"),
    "Option": ("Option", "none", "some"),
    "Path": ("refl", "◌≡◌"),
}


def prelude(body):
    # No wildcard imports or unused names. Names emitted by the renderer
    # are atomic and separated only by whitespace, parentheses and commas.
    used = set(re.split(r"[(),\s]+", body))
    for op in ("∷", "≡"):
        if op in used:
            used.add("◌" + op + "◌")
    lines = []
    for module, exports in IMPORTS.items():
        names = ", ".join(name for name in exports if name in used)
        if names:
            lines.append(f"from std.{module} use {names}")
    return "\n".join(lines)


TYPES = {"bool": "Bool", "list": "List", "option": "Option"}
CONSTRUCTORS = {"[]": "[]", "::": "◌∷◌", "Some": "some", "None": "none",
                "false": "false", "true": "true"}
PRIMITIVES = {"not": "not", "&&": "◌&&◌", "||": "◌||◌"}
RESERVED = {*TYPES, *TYPES.values(), *CONSTRUCTORS, *CONSTRUCTORS.values(),
            "int", "iarray", "cond", "not", "yes", "no", "refl", "Prim", "Type",
            "pub", "abbrev", "data", "mod", "where", "elim", "use", "from",
            "mutual", "record", "axiom", "infix", "prefix", "postfix", "open"}


def indexed(letter, i):
    # These binders cannot collide with any admitted source name.
    return letter + str(i).translate(str.maketrans("0123456789", "₀₁₂₃₄₅₆₇₈₉"))


def app(head, args):
    return "(" + " ".join([head, *args]) + ")" if args else head


def product(args):
    return "(" + ", ".join(args) + ")"


def constructor(node, args):
    name = node["name"]
    if name == "::":
        x, xs = args
        return f"({x} ∷ {xs})"
    return app(CONSTRUCTORS.get(name, name), args)


def render_type(ty, namespace=""):
    def field(t):
        return render_type(t, namespace)

    tag, *args = ty
    if tag == "param":
        return indexed("A", *args)
    if tag == "tuple":
        return "(" + " × ".join(map(field, args)) + ")"
    if tag == "data":
        name, *fields = args
        return app(TYPES.get(name, namespace + name), list(map(field, fields)))
    raise ValueError("unexpected type in pure module")


def parameters(d):
    return [indexed("A", i) for i in range(d["arity"])]


def variant(d):
    params = parameters(d)
    name = d["name"]
    inputs = "".join(f" ({p} : Type 0)" for p in params)
    access = "pub " if d.get("public", True) else ""
    yield f"{access}data {name}{inputs} : Type 0 where"
    for c in d["constructors"]:
        result = app(name, params)
        signature = " → ".join([*map(render_type, c["fields"]), result])
        yield f"  {c['name']} : {signature}"


def equations(d, error):
    """Expose a split on a formal argument at the head of each clause.

    AnTT checks structural recursion on the clause patterns. Keep the
    original argument available when a branch also reads the whole value.
    """
    params = d["params"]
    if "cases" in d:
        cases = d["cases"]
        position = len(params)
        original = None
    else:
        body = d["body"]
        subject = body.get("subject", {})
        positions = [i for i, p in enumerate(params)
                     if p["op"] == "bind" and subject.get("slot") == p["slot"]]
        if not positions:
            if d["recursive"]:
                error(body, "a recursive function must match directly on one argument")
            yield params, body, None, None
            return
        position, = positions
        cases = body["cases"]
        original = params[position]
    for case in cases:
        patterns = params[:position] + [case["pattern"]] + params[position + 1:]
        yield patterns, case["body"], position, original


class Clause:
    def __init__(self, name, position, error, comparisons, imports):
        self.imports = imports
        self.name = name
        self.position = position
        self.error = error
        self.comparisons = comparisons
        self.smaller = set()
        self.used = set()
        self.blanks = 0

    def pattern(self, p, scope, *, decreasing=False, child=False):
        op = p["op"]
        if op == "any":
            self.blanks += 1
            return indexed("w", self.blanks)
        if op == "bind":
            slot = p["slot"]
            if slot in scope:
                self.error(p, "repeated binding")
            scope[slot] = p["type"]
            if decreasing and child:
                self.smaller.add(slot)
            return indexed("x", slot)
        args = [self.pattern(a, scope, decreasing=decreasing, child=True) for a in p["args"]]
        if op == "tuple":
            return product(args)
        if op == "construct":
            return constructor(p, args)
        self.error(p, "unsupported pattern")

    def expression(self, e, scope):
        op = e["op"]
        if op == "var":
            slot = e["slot"]
            if scope.get(slot) != e["type"]:
                self.error(e, "unbound or polymorphic local variable")
            self.used.add(slot)
            return indexed("x", slot)
        if op in ("record", "field"):
            # Introduce a single case for a read or functional update.
            # Its fresh binders are separate from source variables.
            slots = [indexed("r", i) for i in range(e["width"])]
            if op == "field":
                answer = slots[e["index"]]
            else:
                fields = [slots[i] if item is None else self.expression(item, scope)
                          for i, item in enumerate(e["args"])]
                answer = constructor(e, fields)
                if e["base"] is None:
                    return answer
            subject = self.expression(e["base"], scope)
            return f"(elim {subject} [ {constructor(e, slots)} ↦ {answer} ])"
        if op == "let":
            value = self.expression(e["value"], scope)
            inner = scope.copy()
            var = self.pattern(e["pattern"], inner)
            return f"(let {var} = {value} in {self.expression(e['body'], inner)})"
        if op == "match":
            subject = self.expression(e["subject"], scope)
            branches = []
            for case in e["cases"]:
                inner = scope.copy()
                pat = self.pattern(case["pattern"], inner)
                rhs = self.expression(case["body"], inner)
                branches.append(f"{pat} ↦ {rhs}")
            return f"(elim {subject} [ {' | '.join(branches)} ])"
        args = [self.expression(arg, scope) for arg in e["args"]]
        if op == "import":
            if e["name"] not in self.imports:
                self.error(e, "call has no verified dependency")
            return app(self.imports[e["name"]], args)
        if op == "call":
            if e["name"] == self.name:
                arg = e["args"][self.position]
                if arg.get("slot") not in self.smaller:
                    self.error(arg, "recursive call must use a strict part of the matched argument")
            return app(e["name"], args)
        if op == "construct":
            return constructor(e, args)
        if op == "tuple":
            return product(args)
        if op == "if":
            return app("cond", args)
        if op == "primitive":
            if e["name"] == "=":
                family = e["family"]
                self.comparisons.add(family)
                return app(derive.equality(family), args)
            return app(PRIMITIVES[e["name"]], args)
        self.error(e, "unsupported operation")

    def render(self, params, body, original):
        scope = {}
        patterns = [self.pattern(p, scope, decreasing=(i == self.position))
                    for i, p in enumerate(params)]
        if original is not None:
            alias = self.pattern(original, scope)
        result = self.expression(body, scope)
        if original is not None and original["slot"] in self.used:
            result = f"(let {alias} = {patterns[self.position]} in {result})"
        return " ".join([self.name, *patterns, "=", result])


def arrow(d):
    implicit = [f"{{{p} : Type 0}}" for p in parameters(d)]
    return " → ".join([*implicit, *map(render_type, d["inputs"]), render_type(d["output"])])


def function(d, error, comparisons, imports):
    name = d["name"]
    signature = arrow(d)
    access = "pub " if d.get("public", True) else ""
    yield f"abbrev {access}{name} : {signature}"
    for params, body, position, original in equations(d, error):
        if [p["type"] for p in params] != d["inputs"] or body["type"] != d["output"]:
            error(body, "clause disagrees with its signature")
        yield Clause(name, position, error, comparisons, imports).render(params, body, original)


def specialize(name, types):
    return " ".join([name, *(f"{{{indexed('A', i)} = {a}}}" for i, a in enumerate(types))])


def predicate(d, *, explicit):
    """One statement for a generated check and its authored replacement."""
    variables = [indexed("p", i) for i in range(len(d["inputs"]))]
    types = parameters(d)
    binders = [f"({a} : Type 0)" if explicit else f"{{{a} : Type 0}}" for a in types]
    binders.extend(f"({var} : {render_type(ty)})" for var, ty in zip(variables, d["inputs"], strict=True))
    expr = " ".join([specialize(d["name"], types), *variables])
    return " → ".join([*binders, f"{expr} ≡ true"])


def goal(d):
    name = d["name"]
    label, proof = "Goal_" + name, "proof_" + name
    level = 1 if d["arity"] else 0
    text = f"abbrev pub {label} : Type {level}\n{label} = {predicate(d, explicit=True)}"
    variables = [indexed("p", i) for i in range(len(d["inputs"]))]
    head = " ".join([proof, *parameters(d), *variables])
    return dict(goal=text, template=f"{proof} : Code.{label}\n{head} = ?\n")


def written(declarations, manual):
    return {"proof_" + d["name"]: goal(d)["goal"] for d in derive.marked(declarations)
            if d["name"] in manual}


def proof(d, rows):
    name = "check_" + d["name"]
    yield f"pub {name} : {predicate(d, explicit=False)}"
    for row in rows:
        yield f"{name} {' '.join(row)} = refl"


def split(declarations, domains):
    """Expose an outer shape, keeping recursive tails and opaque fields arbitrary."""
    families = derive.families(declarations)
    records = {d["name"]: d for d in declarations if "labels" in d}

    def cases(index, ty):
        def variables(n):
            return [indexed("v", index) + indexed("x", i) for i in range(n)]

        if ty[0] == "param":
            return 1, variables(1)
        if ty[0] == "tuple":
            return 1, [product(variables(len(ty) - 1))]
        if ty[0] == "data" and ty[1] in records:
            record = records[ty[1]]
            names = variables(len(record["labels"]))
            return data_records.cases(record, ty[2:], names, domains, constructor)
        if ty[0] == "data" and ty[1] in families:
            rows = [constructor({"name": tag}, variables(len(fields))) for tag, fields in families[ty[1]]]
            return len(rows), rows
        return 0, []
    return cases


def declare(d, seen, error):
    for item in [d, *d.get("constructors", [])]:
        name = item["name"]
        if name in seen or name in RESERVED or not re.fullmatch("[a-zA-Z][a-zA-Z0-9_]*", name):
            error(item, f"choose a distinct, unreserved name for {name} using letters, digits and _")
        seen.add(name)


def render(file, declarations, budget=4096, *, imports=(), manual=(), symbolic=True):
    def error(node, reason):
        raise Issue(file, node["span"], "V201", "unsupported", reason)

    for d in declarations:
        if machine_types.uses(d):
            error(d, "machine operations require safety obligations")
    seen = {prefix + d["name"] for d in derive.marked(declarations) for prefix in ("check_", "Goal_")}
    data_records.validate(declarations, error)
    parts = []
    domains = derive.enumerations(declarations)
    compared = set()
    arguments = {d["name"]: indexed("op", i) for i, d in enumerate(imports)}
    types = []
    for d in declarations:
        declare(d, seen, error)
        if d["kind"] == "data":
            part = "\n".join(variant(d))
            if imports:
                types.append(part)
                continue
        elif d["kind"] == "function":
            needed = set()
            part = "\n".join(function(d, error, needed, arguments))
            for family in sorted(needed - compared):
                parts.append("\n".join(derive.compare(family, domains[family])))
            compared.update(needed)
        else:
            error(d, "expected a type or function")
        parts.append(part)
    if imports:
        # Local data types stay independent of the operations. The
        # caller and its recursive functions receive only those operations
        # that the captured implementation actually invoked.
        params = " ".join(f"({arguments[d['name']]} : {arrow(d)})" for d in imports)
        block = indent("\n\n".join(parts), "  ")
        parts = [*types, f"mod _ {params} where\n{block}"]
    else:
        shapes = split(declarations, domains) if symbolic else None
        for d, rows in derive.proofs(file, declarations, budget, split=shapes, manual=manual):
            parts.append(goal(d)["goal"] if rows is None else "\n".join(proof(d, rows)))
    body = "\n\n".join(parts)
    return ("\n\n".join(filter(None, [prelude(body), body])) + "\n").encode()
