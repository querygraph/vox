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


class Shapes:
    def __init__(self, declarations, domains):
        self.domains = domains
        self.families = derive.families(declarations)
        self.records = {d["name"]: d for d in declarations if "labels" in d}
        self.induct = dict(inductions(declarations, self.families))

    def outer(self, ty, prefix):
        def variables(n):
            return [prefix + indexed("x", i) for i in range(n)]

        if ty == ["data", "int"]:
            return data_integer.cases(prefix)
        if ty[0] in ("param", "arrow"):
            return [prefix]
        if ty[0] == "tuple":
            return [product(variables(len(ty) - 1))]
        return [constructor({"name": tag}, variables(len(fields)))
                for tag, fields in self.families[ty[1]]]

    def step(self, family, prefix):
        """Open one constructor per nonrecursive field. Count before expanding."""
        def arm(tag, fields):
            parts, children = [], []
            for i, field in enumerate(fields):
                var = prefix + indexed("x", i)
                if self_reference(family, field):
                    parts.append([var])
                    children.append(var)
                else:
                    ty = family[field[1] + 2] if field[0] == "param" else field
                    parts.append(self.outer(ty, var))
            count = prod(map(len, parts))
            return count, (Step(constructor({"name": tag}, args), tuple(children))
                           for args in cartesian(*parts))

        rows = [arm(tag, fields) for tag, fields in self.families[family[1]]]
        return sum(count for count, _ in rows), chain.from_iterable(group for _, group in rows)

    def __call__(self, d, index, ty):
        prefix = indexed("v", index)
        if self.induct.get(d["name"]) == index:
            return self.step(ty, prefix)
        if ty[0] == "data" and ty[1] in self.records:
            record = self.records[ty[1]]
            names = [prefix + indexed("x", i) for i in range(len(record["labels"]))]
            return data_records.cases(record, ty[2:], names, self.domains, constructor)
        if ty[0] == "param":
            prefix += indexed("x", 0)
        rows = self.outer(ty, prefix)
        return len(rows), rows
