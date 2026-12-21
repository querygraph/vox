"""Translate the resolved, pure fragment to ordinary AnTT data and equations.

There is no answer table. Each clause comes from one typed body. The
generated module is closed before the author's file imports it.
"""
import re
from textwrap import indent

import data_integer
import data_records
from data_shapes import CONSTRUCTORS, Shapes, Step, app, constructor, indexed, product
import derive
import machine_types
import type_instance
from diagnostics import Issue

IMPORTS = {
    "Bool": ("Bool", "false", "true", "cond", "not", "◌&&◌", "◌||◌"),
    "Int": ("ℤ", "pos₀", "negsuc₀"),
    "Nat": ("ℕ", "zero₀", "suc₀", "◌+◌"),
    "List": ("List", "[]", "◌∷◌"),
    "Option": ("Option", "none", "some"),
    "Path": ("refl", "◌≡◌"),
}


def tokens(body):
    return set(re.split(r"[(),\s]+", body))


def prelude(body, imported=()):
    # No wildcard imports or unused names. Names emitted by the renderer
    # are atomic and separated only by whitespace, parentheses and commas.
    used = tokens(body)
    for op in ("∷", "≡", "+"):
        if op in used:
            used.add("◌" + op + "◌")
    lines = []
    for module, exports in IMPORTS.items():
        names = ", ".join((f"{name[:-1]} as {name}" if name.endswith("₀") else name)
                          for name in exports if name in used and name not in imported)
        if names:
            lines.append(f"from std.{module} use {names}")
    return "\n".join(lines)


TYPES = {"int": "ℤ", "bool": "Bool", "list": "List", "option": "Option"}
PRIMITIVES = {"not": "not", "&&": "◌&&◌", "||": "◌||◌"}
RESERVED = {*TYPES, *TYPES.values(), *CONSTRUCTORS, *CONSTRUCTORS.values(),
            "iarray", "cond", "not", "yes", "no", "refl", "Prim", "Type",
            "pub", "abbrev", "data", "mod", "where", "elim", "use", "from",
            "mutual", "record", "axiom", "infix", "prefix", "postfix", "open"}


def render_type(ty, namespace=""):
    def field(t):
        return render_type(t, namespace)

    tag, *args = ty
    if tag == "param":
        return indexed("A", *args)
    if tag == "arrow":
        return "(" + " → ".join(map(field, args)) + ")"
    if tag == "tuple":
        return "(" + " × ".join(map(field, args)) + ")"
    if tag == "data":
        name, *fields = args
        return app(TYPES.get(name, namespace + name), list(map(field, fields)))
    raise ValueError("unexpected type in pure module")


def binding(name, ty, value, body):
    return f"(let {name} : {render_type(ty)} = {value} in {body})"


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
                     if p["op"] == "bind" and subject.get("op") == "var" and subject["slot"] == p["slot"]]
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
    def __init__(self, name, position, error, comparisons, imports, functions):
        self.functions = functions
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

    def variable(self, e, scope, ty):
        slot = e["slot"]
        if scope.get(slot) != ty:
            self.error(e, "unbound or polymorphic local variable")
        self.used.add(slot)
        return indexed("x", slot)

    def eliminate(self, subject, cases, scope):
        branches = []
        for case in cases:
            inner = scope.copy()
            pat = self.pattern(case["pattern"], inner)
            rhs = self.expression(case["body"], inner)
            if len(cases) == 1 and case["pattern"]["op"] in ("bind", "any", "tuple"):
                return binding(pat, case["pattern"]["type"], subject, rhs)
            branches.append(f"{pat} ↦ {rhs}")
        # A branch may still use the entire value matched by the
        # source. Its result type never depends on that value. Giving
        # the motive lets AnTT keep the outer binding available.
        result = render_type(cases[0]["body"]["type"])
        return f"(elim {subject} as (λ _. {result}) [ {' | '.join(branches)} ])"

    def abstraction(self, e, scope):
        if e["op"] == "lambda" and e["pattern"]["op"] in ("bind", "any"):
            inner = scope.copy()
            param = self.pattern(e["pattern"], inner)
            body = self.expression(e["body"], inner)
        else:
            self.blanks += 1
            param = indexed("w", self.blanks)
            body = self.eliminate(param, e.get("cases", [e]), scope)
        return f"(λ {param}. {body})"

    def instance(self, e, inputs, result):
        fn = self.functions[e["name"]]
        values = type_instance.arguments(fn, inputs, result)
        if values is None:
            self.error(e, "call does not match the full type of its function")
        return specialize(e["name"], map(render_type, values))

    def expression(self, e, scope):
        op = e["op"]
        if op == "var":
            return self.variable(e, scope, e["type"])
        if op in ("lambda", "lambda_cases"):
            return self.abstraction(e, scope)
        if op == "integer":
            if e["type"] != machine_types.INT or type(e["value"]) is not int:
                self.error(e, "expected a signed integer literal")
            return data_integer.number(e["value"])
        if op == "negation":
            return "not"
        if op == "reference":
            if e["name"] == self.name:
                self.error(e, "a recursive function must be called directly on a strict part")
            _, domain, result = e["type"]
            return "(" + self.instance(e, [domain], result) + ")"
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
            result = render_type(e["type"])
            return f"(elim {subject} as (λ _. {result}) [ {constructor(e, slots)} ↦ {answer} ])"
        if op == "let":
            value = self.expression(e["value"], scope)
            inner = scope.copy()
            var = self.pattern(e["pattern"], inner)
            return binding(var, e["value"]["type"], value, self.expression(e["body"], inner))
        if op == "match":
            subject = self.expression(e["subject"], scope)
            return self.eliminate(subject, e["cases"], scope)
        args = [self.expression(arg, scope) for arg in e["args"]]
        if op == "apply":
            arg, = e["args"]
            fn = self.variable(e, scope, ["arrow", arg["type"], e["type"]])
            return app(fn, args)
        if op == "import":
            if e["name"] not in self.imports:
                self.error(e, "call has no verified dependency")
            return app(self.imports[e["name"]], args)
        if op == "call":
            if e["name"] == self.name:
                arg = e["args"][self.position]
                if arg["op"] != "var" or arg["slot"] not in self.smaller:
                    self.error(arg, "recursive call must use a strict part of the matched argument")
            head = self.instance(e, [a["type"] for a in e["args"]], e["type"])
            return app(head, args)
        if op == "construct":
            return constructor(e, args)
        if op == "tuple":
            return product(args)
        if op == "if":
            return app("cond", args)
        if op == "primitive":
            if e.get("family") == "int":
                test = data_integer.TABLE.get(e["name"])
                if (not test or len(args) != 2 or e["type"] != machine_types.BOOL
                        or any(a["type"] != machine_types.INT for a in e["args"])):
                    self.error(e, "expected a comparison of two integers")
                return app("orderInt₀ " + test, args)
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
            result = binding(alias, original["type"], patterns[self.position], result)
        head = specialize(self.name, parameters(self.functions[self.name]))
        return " ".join([head, *patterns, "=", result])


def arrow(d):
    implicit = [f"{{{p} : Type 0}}" for p in parameters(d)]
    return " → ".join([*implicit, *map(render_type, d["inputs"]), render_type(d["output"])])


def function(d, error, comparisons, imports, functions):
    name = d["name"]
    signature = arrow(d)
    access = "pub " if d.get("public", True) else ""
    yield f"abbrev {access}{name} : {signature}"
    for params, body, position, original in equations(d, error):
        if [p["type"] for p in params] != d["inputs"] or body["type"] != d["output"]:
            error(body, "clause disagrees with its signature")
        clause = Clause(name, position, error, comparisons, imports, functions)
        yield clause.render(params, body, original)


def specialize(name, types):
    return " ".join([name, *(f"{{{indexed('A', i)} = {a}}}" for i, a in enumerate(types))])


def predicate(d, *, explicit):
    """One statement for a generated check and its authored replacement."""
    variables = [indexed("p", i) for i in range(len(d["inputs"]))]
    types = parameters(d)
    binders = [f"({a} : Type 0)" if explicit else f"{{{a} : Type 0}}" for a in types]
    binders.extend(f"({var} : {render_type(ty)})" for var, ty in zip(variables, d["inputs"], strict=True))
    expr = derive.application(d, variables, head=lambda fn: specialize(fn["name"], parameters(fn)))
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
    name = derive.claim(d)
    yield f"pub {name} : {predicate(d, explicit=False)}"
    for head, rhs in clauses(d, rows, name, explicit=False):
        yield f"{head} = {rhs}"


def clauses(d, rows, name, *, explicit):
    for row in rows:
        args = list(row)
        head = " ".join([name, *parameters(d)]) if explicit else name
        rhs = "refl"
        for i, value in enumerate(row):
            if isinstance(value, Step):
                args[i] = value.pattern
                if value.children:
                    if not explicit:
                        head = specialize(name, parameters(d))
                    calls = [app(head, [*args[:i], child, *args[i+1:]]) for child in value.children]
                    rules = calls[0] if len(calls) == 1 else product(calls)
                    rhs = "Prim.simp " + rules
                break
        yield f"{head} {' '.join(args)}", rhs


def split_goal(file, declarations, name, limit):
    """Draft clauses for a companion. The suggestions have not run in AnTT."""
    others = {d["name"] for d in derive.marked(declarations) if d["name"] != name}
    shapes = Shapes(declarations, derive.enumerations(declarations))
    selected = derive.proofs(file, declarations, derive.Budget(limit), split=shapes, manual=others)
    d, rows = next((d, rows) for d, rows in selected if d["name"] == name)
    label = "proof_" + name
    lines = [f"{label} : Code.Goal_{name}"]
    for lhs, suggestion in clauses(d, rows, label, explicit=True):
        lines.append(f"{lhs} = ?  -- Try {suggestion}")
    body = "\n".join(lines) + "\n"
    used = tokens(body)
    imports = [prelude(body)]
    tags = [c["name"] for t in declarations for c in t.get("constructors", [])
            if c["name"] in used]
    if tags:
        imports.append("from Code use " + ", ".join(tags))
    return "\n".join([*imports, "", "-- Unchecked suggestions. Replace each ? with a proof.", body])


def declare(d, seen, error):
    for item in [d, *d.get("constructors", [])]:
        name = item["name"]
        if name in seen or name in RESERVED or not re.fullmatch("[a-zA-Z][a-zA-Z0-9_]*", name):
            error(item, f"choose a distinct, unreserved name for {name} using letters, digits and _")
        seen.add(name)


def render(file, declarations, budget=4096, *, imports=(), manual=(), symbolic=True):
    parts = sections(file, declarations, budget, imports=imports, manual=manual, symbolic=symbolic)
    return ("\n\n".join(filter(None, parts)) + "\n").encode()


def sections(file, declarations, budget, *, imports=(), manual=(), symbolic=True,
             imported=(), reserved=()):
    def error(node, reason):
        raise Issue(file, node["span"], "V201", "unsupported", reason)

    if machine := machine_types.boundary(declarations):
        error(machine, "machine operations require safety obligations")
    for d in declarations:
        if any(k in d and "uid" not in d[k] for k in ("requires", "ensures")):
            error(d, "resolve the predicates against the interface first")
    seen = {name for d in derive.marked(declarations) for name in (derive.claim(d), "Goal_" + d["name"])}
    seen.update(reserved)
    data_records.validate(declarations, error)
    parts = []
    domains = derive.enumerations(declarations)
    compared = set()
    arguments = {d["name"]: indexed("op", i) for i, d in enumerate(imports)}
    types = []
    functions = {}
    for d in declarations:
        declare(d, seen, error)
        if d["kind"] == "data":
            part = "\n".join(variant(d))
            if imports:
                types.append(part)
                continue
        elif d["kind"] == "function":
            needed = set()
            functions[d["name"]] = d
            part = "\n".join(function(d, error, needed, arguments, functions))
            if gate := d.get("gate"):
                functions[gate["name"]] = gate
                part += "\n\n" + "\n".join(function(gate, error, needed, arguments, functions))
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
        shapes = Shapes(declarations, domains) if symbolic else None
        for d, rows in derive.proofs(file, declarations, budget, split=shapes, manual=manual):
            parts.append(goal(d)["goal"] if rows is None else "\n".join(proof(d, rows)))
    body = "\n\n".join(parts)
    body = "\n\n".join([*data_integer.support(body), body])
    return prelude(body, imported), body
