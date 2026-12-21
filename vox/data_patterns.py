"""Share one binding environment across the alternatives of an OxCaml pattern."""
from data_shapes import app, constructor, indexed, product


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


class Patterns:
    def __init__(self, error):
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

    def alternatives(self, cases, scope, expression, render_type):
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
                if not shared:
                    rhs = expression(case["body"], inner)
                else:
                    slots = sorted(inner.keys() - scope.keys())
                    types = [(slot, inner[slot][0]) for slot in slots]
                    if i == 0:
                        expected = types
                        name = indexed("arm", len(definitions))
                        local = scope.copy()
                        local.update((s, (t, indexed("x", s))) for s, t in types)
                        body = expression(case["body"], local)
                        signature = " → ".join([*(render_type(t) for _, t in types),
                                                render_type(case["body"]["type"])])
                        if slots:
                            args = " ".join(local[s][1] for s in slots)
                            body = f"(λ {args}. {body})"
                        definitions.append(f"let {name} : {signature} = {body} in ")
                    elif types != expected:
                        self.error(p, "alternatives bind different variables")
                    rhs = app(name, [inner[s][1] for s in slots])
                branches.append(f"{pat} ↦ {rhs}")
        return "".join(definitions), " | ".join(branches)
