"""Immutable records shared by an arithmetic caller and its workers."""
from dataclasses import dataclass

import data_records
from data_shapes import indexed
from diagnostics import Issue
from machine_types import BOOL, INT, array, render, value


def layouts(body):
    return {d["name"]: d for d in body if "labels" in d and not d["arity"]
            and all(t in (INT, BOOL) for t in fields(d))}


def fields(record):
    tag, = record["constructors"]
    return tag["fields"]


def get(records, ty):
    if len(ty) == 2 and ty[0] == "data":
        return records.get(ty[1])
    return None


def bind(d, records):
    """Keep each function's layout dependencies explicit and local."""
    if d["recursive"] or not value(d["output"][2] if array(d["output"]) else d["output"]):
        return None
    used = {}
    for ty in d["inputs"]:
        if record := get(records, ty):
            used[ty[1]] = record
        elif not value(ty[2] if array(ty) else ty):
            return None
    return dict(d, layouts=used) if used else None


def validate(file, functions):
    selected = [d for d in functions if d.get("layouts")]
    if selected:
        records = {k: v for d in selected for k, v in d["layouts"].items()}

        def fail(e, reason):
            raise Issue(file, e["span"], "V201", "unsupported", reason)
        data_records.validate([*records.values(), *selected], fail)


def projection(family, position):
    return indexed("field", position) + family


def definitions(functions):
    layouts = {k: v for d, _ in functions.values() for k, v in d.get("layouts", {}).items()}
    for name, record in layouts.items():
        tag, = record["constructors"]
        for index, ty in enumerate(fields(record)):
            getter = projection(name, index)
            params = ["_"] * len(record["labels"])
            params[index] = "v₀"
            case = " ".join([tag["name"], *params])
            yield (f"abbrev pub {getter} : {name} → {render(ty)}\n"
                   f"{getter} ({case}) = v₀")


@dataclass(frozen=True)
class Row:
    record: dict
    values: tuple

    def literal(self, scalar):
        fields = {label["name"]: scalar(value)
                  for label, value in zip(self.record["labels"], self.values, strict=True)}
        return dict(record=self.record["name"], fields=fields)
