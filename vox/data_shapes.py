"""Constructor cases and strict children available for induction."""
from dataclasses import dataclass
from itertools import chain, product as cartesian
from math import prod

import data_integer
import data_records
import derive


CONSTRUCTORS = {"[]": "[]", "::": "◌∷◌", "Some": "some", "None": "none",
                "false": "false", "true": "true"}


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


@dataclass(frozen=True)
class Step:
    pattern: str
    children: tuple


def terms(node):
    if isinstance(node, list):
        for item in node:
            yield from terms(item)
    elif isinstance(node, dict):
        if "op" in node:
            yield node
        for item in node.values():
            yield from terms(item)


def self_reference(ty, field):
    """A direct recursive field preserves every parameter in order."""
    return (field[:2] == ty[:2] and field[2:] == [["param", i] for i in range(len(ty) - 2)])


def induction_inputs(d, earlier):
    # The function itself recurses on the argument it matches. A wrapper
    # can pass a different argument to that function. Only try induction
    # on inputs that reach a recursive call.
    if d["recursive"]:
        if "cases" in d:
            return {len(d["params"])}
        slot = d["body"]["subject"]["slot"]
        return {i for i, p in enumerate(d["params"]) if p.get("slot") == slot}
    if not earlier:
        return set()

    def variables(e):
        return {v["slot"] for v in terms(e) if v["op"] == "var"}

    aliases, used = {}, set()
    for node in terms(d):
        if node["op"] == "let" and node["pattern"]["op"] == "bind":
            aliases[node["pattern"]["slot"]] = node["value"]
        if node["op"] == "call":
            for index in earlier.get(node["name"], ()):
                used.update(variables(node["args"][index]))

    # Slots are unique within a definition. Visit only bindings that
    # contribute to a selected argument, including aliases of aliases.
    pending = list(used)
    while pending:
        slot = pending.pop()
        if slot in aliases:
            more = variables(aliases[slot]) - used
            pending.extend(more)
            used.update(more)
    return {i for i, p in enumerate(d["params"]) if p.get("slot") in used}


def inductions(declarations, families):
    # There are no forward calls. Try one structural input per property.
    earlier = {}
    for d in declarations:
        if d["kind"] != "function":
            continue
        used = induction_inputs(d, earlier)
        if not used:
            continue
        earlier[d["name"]] = used
        if not derive.requested(d):
            continue
        for i in sorted(used):
            ty = d["inputs"][i]
            if ty[0] == "data" and any(self_reference(ty, f)
                                       for _, fields in families.get(ty[1], ()) for f in fields):
                yield d["name"], i
                break


def tested_fields(declarations, domains):
    """Only split a finite field if this property's code matches on its tag."""
    def patterns(node):
        if isinstance(node, list):
            for value in node:
                yield from patterns(value)
        if isinstance(node, dict):
            if "pattern" in node:
                yield from terms(node["pattern"])
            for value in node.values():
                yield from patterns(value)

    seen = {}
    for d in declarations:
        if d["kind"] != "function":
            continue
        # The compiler reuses the same slot for each alternative.
        # A guard may inspect the field through any of those binders.
        guarded = {e["slot"] for node in chain([d], terms(d))
                   for case in node.get("cases", []) if "guard" in case
                   for e in terms(case["guard"]) if e["op"] == "var"}
        fields = set()
        for p in patterns(d):
            if p["op"] == "construct":
                for i, part in enumerate(p["args"]):
                    if any((t["op"] == "construct" and t["family"] in domains)
                           or (t["op"] == "bind" and t["slot"] in guarded)
                           for t in terms(part)):
                        fields.add((p["name"], i))
        uses = {t["name"] for t in terms(d) if t["op"] in ("call", "reference")}
        uses.update(d[k]["name"] for k in ("requires", "ensures") if k in d)
        for name in uses:
            fields.update(seen.get(name, ()))
        seen[d["name"]] = fields
    return seen


def combinations(parts):
    # itertools.product forces each input. Stay lazy through the
    # case-budget check even when an argument has many finite fields.
    yield from cartesian(*parts)


class Shapes:
    def __init__(self, declarations, domains):
        self.domains = domains
        self.families = derive.families(declarations)
        self.records = {d["name"]: d for d in declarations if "labels" in d}
        self.induct = dict(inductions(declarations, self.families))
        self.tested = tested_fields(declarations, domains)

    def outer(self, ty, prefix, tested):
        if ty == ["data", "int"]:
            return 3, data_integer.cases(prefix)
        if ty[0] in ("param", "arrow"):
            return 1, [prefix]
        if ty[0] == "tuple":
            return 1, [product([prefix + indexed("x", i) for i in range(len(ty) - 1)])]

        def arm(tag, fields):
            parts = []
            for i, field in enumerate(fields):
                var = prefix + indexed("x", i)
                t = ty[field[1] + 2] if field[0] == "param" else field
                choices = self.domains.get(t[1]) if t[0] == "data" and (tag, i) in tested else None
                parts.append(choices or (var,))
            count = prod(map(len, parts))
            return count, (constructor({"name": tag}, row) for row in combinations(parts))

        arms = [arm(tag, fields) for tag, fields in self.families[ty[1]]]
        return sum(n for n, _ in arms), chain.from_iterable(rows for _, rows in arms)

    def step(self, family, prefix, tested):
        """Keep the strict children and split other fields by constructor."""
        def arm(tag, fields):
            count, parts, children = 1, [], []
            for i, field in enumerate(fields):
                var = prefix + indexed("x", i)
                if self_reference(family, field):
                    parts.append([var])
                    children.append(var)
                else:
                    ty = family[field[1] + 2] if field[0] == "param" else field
                    n, options = self.outer(ty, var, tested)
                    count *= n
                    parts.append(options)
            return count, (Step(constructor({"name": tag}, args), tuple(children))
                           for args in combinations(parts))

        rows = [arm(tag, fields) for tag, fields in self.families[family[1]]]
        return sum(count for count, _ in rows), chain.from_iterable(group for _, group in rows)

    def __call__(self, d, index, ty):
        prefix = indexed("v", index)
        if self.induct.get(d["name"]) == index:
            return self.step(ty, prefix, self.tested[d["name"]])
        if ty[0] == "data" and ty[1] in self.records:
            record = self.records[ty[1]]
            names = [prefix + indexed("x", i) for i in range(len(record["labels"]))]
            return data_records.cases(record, ty[2:], names, self.domains, constructor)
        if ty[0] == "param":
            prefix += indexed("x", 0)
        return self.outer(ty, prefix, self.tested[d["name"]])
