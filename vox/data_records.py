"""A pure record is a single constructor in declaration order."""
from itertools import product
from math import prod

import data_integer


def validate(declarations, error):
    records = {d["name"]: d for d in declarations if "labels" in d}
    if not records:
        return

    def visit(node):
        if isinstance(node, list):
            for item in node:
                visit(item)
        elif isinstance(node, dict):
            if node.get("op") in ("field", "record") or "width" in node:
                check(node)
            for item in node.values():
                visit(item)

    def check(node):
        family = records.get(node["family"])
        if not family or node["name"] != family["constructors"][0]["name"]:
            error(node, "unexpected record constructor")
        labels = family["labels"]
        if node["width"] != len(labels):
            error(node, "unexpected layout for record")
        if node["op"] == "field":
            i = node["index"]
            if (type(i) is not int or not 0 <= i < len(labels)
                    or node["label"] != labels[i]["name"] or node["uid"] != labels[i]["uid"]):
                error(node, "projection disagrees with the declared field")
            ty = node["base"]["type"]
        else:
            if len(node["args"]) != len(labels) or (node.get("base") is None and None in node["args"]):
                error(node, "unexpected field count in record")
            ty = node["type"]
        if ty[:2] != ["data", node["family"]]:
            error(node, "unexpected record type")

    for d in records.values():
        ctors, labels = d["constructors"], d["labels"]
        if (not labels or len(ctors) != 1 or len(ctors[0]["fields"]) != len(labels)
                or len({v["name"] for v in labels}) != len(labels)
                or len({v["uid"] for v in labels}) != len(labels)):
            error(d, "record fields must be distinct")
    visit(declarations)


def cases(d, args, names, domains, constructor):
    """Split finite fields only. Count before taking the product."""
    tag, = d["constructors"]
    choices = []
    for ty, var in zip(tag["fields"], names, strict=True):
        if ty[0] == "param":
            ty = args[ty[1]]
        enum = domains.get(ty[1]) if len(ty) == 2 and ty[0] == "data" else None
        choices.append(data_integer.cases(var) if ty == ["data", "int"] else enum or (var,))
    count = prod(map(len, choices))
    return count, (constructor(tag, row) for row in product(*choices))


def literal(unit, d, fields):
    items = [f"{unit}.{label['name']} = {x}" for label, x in zip(d["labels"], fields, strict=True)]
    ty = unit + "." + d["name"]
    n = d["arity"]
    if n:
        parameters = "_" if n == 1 else "(" + ", ".join(["_"] * n) + ")"
        ty = parameters + " " + ty
    return "({ " + "; ".join(items) + " } : " + ty + ")"
