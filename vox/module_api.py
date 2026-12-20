"""The functions a proof can name and the obligations on those functions."""
from pathlib import Path

from diagnostics import Issue


def shape(d):
    # Compare structural types up to renaming, ignoring source locations,
    # UIDs and attributes. A valid OCaml signature can specialize a type.
    # Until we translate that coercion, the proof must use the exact type.
    if d["kind"] == "function":
        return d["arity"], d["inputs"], d["output"]
    return d["arity"], [(c["name"], c["fields"]) for c in d["constructors"]]


def declarations(file, report):
    """Apply the public signature without changing the captured CMT."""
    body = report["declarations"]
    if "signature" not in report:
        return body
    interface = Path(file).with_suffix(".mli").name
    items = report["signature"]["declarations"]
    public = {}
    for d in items:
        key = d["kind"], d["name"]
        if key in public:
            raise Issue(interface, d["span"], "V201", "unsupported", "duplicate declaration")
        public[key] = d

    result = []
    for d in body:
        spec = public.pop((d["kind"], d["name"]), None)
        if spec is None:
            if d.get("check"):
                raise Issue(file, d["check"], "V201", "unsupported",
                            "export a property in the signature before requesting a check")
            result.append(dict(d, public=False))
            continue
        if shape(spec) != shape(d):
            raise Issue(interface, spec["span"], "V201", "unsupported",
                        f"expected the full implementation type of {d['name']} without specialization")
        if spec.get("check"):
            d = dict(d, check=spec["check"], check_file=interface)
        result.append(d)
    if public:
        raise ValueError("signature declaration without an implementation")
    return result


def required(file, report):
    for item in report.get("signature", {}).get("declarations", []):
        if item.get("law"):
            name = "law_" + item["name"]
            yield name, Issue(Path(file).with_suffix(".mli"), item["law"], "V301", "contract",
                              f"the signature requires {name} in {file}")
