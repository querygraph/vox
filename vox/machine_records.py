"""Immutable record inputs, results and updates in arithmetic functions."""
from dataclasses import dataclass

import data_records
from data_shapes import indexed, terms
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
    if not records or d["recursive"]:
        return None
    used = {}
    for ty in [*d["inputs"], d["output"]]:
        if array(ty):
            ty = ty[2]
        if record := get(records, ty):
            used[ty[1]] = record
        elif not value(ty):
            return None
    # Local records can disappear before the final result. Their
    # type is still needed for let bindings, projections and updates.
    for e in terms(d):
        if record := get(records, e.get("type", ())):
            used[record["name"]] = record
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
    bounded = [d["output"][2] if array(d["output"]) else d["output"]
               for d, _ in functions.values()]
    bounded.extend(t[2] for d, _ in functions.values() for t in d["inputs"] if array(t))
    for name, record in layouts.items():
        tag, = record["constructors"]
        for index, ty in enumerate(fields(record)):
            getter = projection(name, index)
            params = ["_"] * len(record["labels"])
            params[index] = "v₀"
            case = " ".join([tag["name"], *params])
            yield (f"abbrev pub {getter} : {name} → {render(ty)}\n"
                   f"{getter} ({case}) = v₀")
        if ["data", name] in bounded:
            yield from predicate(record)


def validity(layouts, ty):
    if (layout := get(layouts, ty)) and INT in fields(layout):
        return "fits₀" + layout["name"]


def predicate(record):
    """The record predicate and the proof visit the integer slots in order."""
    name = record["name"]
    test = validity({name: record}, ["data", name])
    if test:
        parts = [f"Machine.Fits low₀ high₀ ({projection(name, i)} row₀)"
                 for i, t in enumerate(fields(record)) if t == INT]
        yield (f"abbrev pub {test} : ℤ → ℤ → {name} → Type 0\n"
               f"{test} low₀ high₀ row₀ = {' × '.join(parts)}")


def initializers(e, record, error):
    if not record or e["family"] != record["name"]:
        error(e, "expected a record with a known scalar layout")
    if e["base"] is not None:
        if e["base"]["type"] != e["type"]:
            error(e, "a checked update cannot change the record type")
        yield e["base"]
    for ty, field in zip(fields(record), e["args"], strict=True):
        if field is not None:
            if field["type"] != ty:
                error(field, "field expression has the wrong type")
            yield field


def values(e, args, keep):
    """Only supplied fields evaluate, and the base is evaluated exactly once."""
    stream = iter(args)
    base = next(stream) if e["base"] is not None else None
    return tuple(next(stream) if field is not None else keep(base, i)
                 for i, field in enumerate(e["args"]))


def construct(e, args, impl):
    source = e.source
    names = [indexed("part", i) for i in range(len(args))]

    def keep(row, i):
        return f"({projection(source['family'], i)} {row})"

    parts = values(source, names, keep)
    body = f"({impl}.value ({source['name']} {' '.join(parts)}))"
    for x, a in reversed(list(zip(names, args, strict=True))):
        body = f"({impl}.bind {a} (λ {x}. {body}))"
    return body


@dataclass(frozen=True)
class Row:
    record: dict
    values: tuple

    @classmethod
    def make(cls, record, component):
        values = tuple(component(projection(record["name"], i), ty)
                       for i, ty in enumerate(fields(record)))
        return cls(record, values)

    def components(self):
        for i, value in enumerate(self.values):
            yield projection(self.record["name"], i), value

    def literal(self, scalar):
        fields = {label["name"]: scalar(value)
                  for label, value in zip(self.record["labels"], self.values, strict=True)}
        return dict(record=self.record["name"], fields=fields)
