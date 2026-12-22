"""Share one binding environment across the alternatives of an OxCaml pattern."""
from data_shapes import app, constructor, indexed, product, terms


def has_guard(cases):
    return any("guard" in case for case in cases)


def guarded_function(d):
    return has_guard(d.get("cases", ())) or any(has_guard(e.get("cases", ())) for e in terms(d))


def direct(d):
    """The typed tree represents a final function pattern as an implicit match."""
    if "cases" not in d:
        return d
    slot = 1 + max((e["slot"] for e in terms(d) if e["op"] == "bind"), default=-1)
    field = dict(slot=slot, type=d["inputs"][-1], span=d["span"])
    param = dict(op="bind", name="arg", **field)
    body = dict(op="match", subject=dict(op="var", **field), span=d["span"],
                cases=d["cases"], type=d["output"])
    return dict(d, params=[*d["params"], param], body=body)


def variants(p, error):
    """In source order. Do not multiply two independent groups of choices."""
    op = p["op"]
    if op == "or":
        return variants(p["left"], error) + variants(p["right"], error)
    if op == "alias":
        return [dict(p, pattern=q) for q in variants(p["pattern"], error)]
    if op in ("tuple", "construct"):
        return [dict(p, args=args) for args in rows(p["args"], error)]
    return [p]


def rows(patterns, error):
    options = [patterns]
    for i, p in enumerate(patterns):
        alternatives = variants(p, error)
        if len(alternatives) > 1:
            if len(options) > 1:
                error(p, "put independent groups of alternatives in separate matches")
            options = [patterns[:i] + [q] + patterns[i + 1:] for q in alternatives]
    return options


def support(body):
    if "pack₀" in body:
        yield "pub data Subject₀ (A : Type 0) : Type 0 where\n  pack₀ : A → Subject₀ A"


class Patterns:
    def __init__(self, error, render_type):
        self.render_type = render_type
        self.error = error
        self.smaller = set()
        self.used = set()
        self.blanks = 0

    def pattern(self, p, scope, *, decreasing=False, child=False):
        op = p["op"]
        if op == "any":
            self.blanks += 1
            return indexed("w", self.blanks)
        if op == "alias":
            part = self.pattern(p["pattern"], scope, decreasing=decreasing, child=child)
            binder = p["binder"]
            self.pattern(binder, scope, decreasing=decreasing, child=child)
            # The constructor pattern is also a term. Its wildcards
            # now have names, including the omitted fields of a record.
            scope[binder["slot"]] = (binder["type"], part)
            return part
        if op == "bind":
            slot = p["slot"]
            if slot in scope:
                self.error(p, "repeated binding")
            value = indexed("x", slot)
            scope[slot] = (p["type"], value)
            if decreasing and child:
                self.smaller.add(slot)
            return value
        args = [self.pattern(a, scope, decreasing=decreasing, child=True) for a in p["args"]]
        if op == "tuple":
            return product(args)
        if op == "construct":
            return constructor(p, args)
        self.error(p, "unsupported pattern")

    def variable(self, e, scope, ty):
        slot = e["slot"]
        if slot not in scope or scope[slot][0] != ty:
            self.error(e, "unbound or polymorphic local variable")
        self.used.add(slot)
        return scope[slot][1]

    def binding(self, name, ty, value, body):
        return f"(let {name} : {self.render_type(ty)} = {value} in {body})"

    def eliminate(self, subject, cases, scope):
        if has_guard(cases):
            return self.guarded(subject, cases, scope)

        def answer(case, inner):
            return self.expression(case["body"], inner)

        return self.decision(subject, cases, scope, answer)

    def decision(self, subject, cases, scope, answer, default=None):
        first = cases[0]["pattern"]
        if len(cases) == 1 and all(p["op"] not in ("or", "construct") for p in terms(first)):
            inner = scope.copy()
            pat = self.pattern(first, inner)
            return self.binding(pat, first["type"], subject, answer(cases[0], inner))

        # AnTT requires an initial constructor in an elimination.
        # Expose one around a product, leaving its fields and the
        # order of the patterns intact, even when they overlap.
        head = first
        while head["op"] in ("or", "alias"):
            head = head["left"] if head["op"] == "or" else head["pattern"]
        wrapped = head["op"] != "construct"
        if wrapped:
            # AnTT needs the product type before it can eliminate pack₀.
            # OxCaml supplies it even for an alias or a wildcard.
            domain = self.render_type(first["type"])
            subject = f"(let packed₀ : Subject₀ {domain} = pack₀ {subject} in packed₀)"
        defs, branches = self.alternatives(cases, scope, answer, wrapped=wrapped)
        if default is not None:
            branches += f" | _ ↦ {default}"
        result = self.render_type(cases[0]["body"]["type"])
        return f"({defs}elim {subject} as (λ _. {result}) [ {branches} ])"

    def guarded(self, subject, cases, scope):
        # Ignoring the guarded cases leaves an exhaustive match. Bind it
        # once. On reaching an earlier unguarded arm it gives exactly the
        # first matching plain result. A failed guard skips the whole arm,
        # including any other alternative that might also have matched.
        plain = [c for c in cases if "guard" not in c]
        if not plain:
            self.error(cases[0]["pattern"], "a guarded match needs exhaustive plain cases")
        source = indexed("subject", 0)
        domain = self.render_type(cases[0]["pattern"]["type"])
        result = self.render_type(cases[0]["body"]["type"])
        normal = indexed("plain", 0)
        bindings = [f"let {source} : {domain} = {subject} in ",
                    f"let {normal} : {result} = {self.eliminate(source, plain, scope)} in "]
        following = normal
        last = max(i for i, c in enumerate(cases) if "guard" in c)
        for i in reversed(range(last + 1)):
            def arm(c, inner):
                if "guard" not in c:
                    return normal
                test = self.expression(c["guard"], inner)
                value = self.expression(c["body"], inner)
                body = app("cond", [test, value, following])
                if "admitted" in c:
                    allowed = self.expression(c["admitted"], inner)
                    return app("cond", [allowed, body, "false"])
                return body

            expr = self.decision(source, [cases[i]], scope, arm, following)
            following = indexed("next", i)
            bindings.append(f"let {following} : {result} = {expr} in ")
        return "(" + "".join(bindings) + following + ")"

    def alternatives(self, cases, scope, answer, *, wrapped):
        # A nested match can itself contain another disjunction. Lift
        # a shared body once so nesting does not duplicate the remaining
        # computation at every level. Explicitly pass the pattern slots.
        definitions, branches = [], []
        for case in cases:
            choices = variants(case["pattern"], self.error)
            shared = len(choices) > 1
            for i, p in enumerate(choices):
                inner = scope.copy()
                pat = self.pattern(p, inner)
                if wrapped:
                    pat = app("pack₀", [pat])
                if not shared:
                    rhs = answer(case, inner)
                else:
                    slots = sorted(inner.keys() - scope.keys())
                    types = [(slot, inner[slot][0]) for slot in slots]
                    if i == 0:
                        expected = types
                        name = indexed("arm", len(definitions))
                        local = scope.copy()
                        local.update((s, (t, indexed("x", s))) for s, t in types)
                        body = answer(case, local)
                        signature = " → ".join([*(self.render_type(t) for _, t in types),
                                                self.render_type(case["body"]["type"])])
                        if slots:
                            args = " ".join(local[s][1] for s in slots)
                            body = f"(λ {args}. {body})"
                        definitions.append(f"let {name} : {signature} = {body} in ")
                    elif types != expected:
                        self.error(p, "alternatives bind different variables")
                    rhs = app(name, [inner[s][1] for s in slots])
                branches.append(f"{pat} ↦ {rhs}")
        return "".join(definitions), " | ".join(branches)
