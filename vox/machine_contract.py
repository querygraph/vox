"""Bind named OxCaml predicates to definitions and check their complete types."""
from diagnostics import Issue
from machine_types import BOOL, INT, array, option, value, uses, CONTRACT_KEYS as KEYS
import type_instance
from machine_search import Search


def interface(file, d, path, spec):
    # Never narrow a public domain behind the caller's back. Either
    # the signature states it or it applies to every input.
    for key in KEYS:
        request = d.get(key)
        marker = spec.get(key)
        # An induction invariant can stay private. It never narrows the
        # domain and is proved for every prefix, including the seed.
        if key == "invariant" and not marker:
            continue
        if request and (not marker or marker["name"] != request["name"]):
            raise Issue(file, request["span"], "V301", "contract",
                        f"declare the same [@@vox.{key} {request['name']}] in {path}")
        if marker:
            d = dict(d, **{key: dict(marker, file=path)})
    return d


def scalar_or_buffer(ty):
    # A predicate may ignore an entire input through a type parameter,
    # or know it is an array but be independent of its contents.
    return value(ty[2]) if array(ty) else value(ty)


def application(pred, inputs):
    return type_instance.arguments(pred, inputs, BOOL, admissible=scalar_or_buffer)


def arguments(clause):
    # Omit identity substitutions from the capture for compatibility
    # with handwritten goals in existing projects.
    if "types" in clause:
        return clause["types"]
    return [["param", i] for i in range(clause["arity"])]


def display(ty):
    if ty[0] == "param":
        i = ty[1]
        return "'" + chr(ord("a") + i) if 0 <= i < 26 else f"'a{i}"
    if ty[0] == "data":
        args = list(map(display, ty[2:]))
        if not args:
            return ty[1]
        head = args[0] if len(args) == 1 else "(" + ", ".join(args) + ")"
        return f"{head} {ty[1]}"
    sep = " * " if ty[0] == "tuple" else " -> "
    return "(" + sep.join(map(display, ty[1:])) + ")"


def signature(inputs, output):
    return " -> ".join(map(display, [*inputs, output]))


def bind(file, declarations):
    """Resolve contracts once after signature inclusion for either translation."""
    declarations = list(declarations)
    machine = uses(declarations)
    earlier = {}
    for d in declarations:
        if d["kind"] == "function":
            if any(key in d for key in KEYS):
                d = resolve(file, d, earlier, machine)
            earlier[d["name"]] = d
        yield d


def reference(d, pred, fail):
    body = d.get("body", {})
    if (body.get("op") not in ("init", "tabulate")
            or pred.get("body", {}).get("op") != "tabulate" or "ranges" in pred["body"]):
        fail("Use [@@vox.same_as f] on an Iarray traversal, Parallel.init or a private fill. "
             "Define f first with a direct traversal or a private fill.")
    if "ensures_each" in d or "ensures" in d:
        fail("State the result predicate on the direct reference.")
    if d["inputs"] != pred["inputs"] or d["output"] != pred["output"]:
        fail("Both functions must accept the same data and return the same type.")
    result = d["output"][2]
    if result not in (INT, BOOL) and not (option(result) and result[2] in (INT, BOOL)):
        fail("Compare arrays of integers, Booleans or options of either.")
    if d.get("requires", {}).get("name") != pred.get("requires", {}).get("name"):
        fail("Use the same precondition on both functions.")

    # The claim compares the lengths as well, including for empty arrays.
    same_length(d, pred, fail)


def same_length(d, pred, fail):
    def parameter(fn):
        length = fn["body"]["length"]
        if length.get("name") == "Iarray.length" and length["args"][0]["op"] == "var":
            slot = length["args"][0]["slot"]
            for i, p in enumerate(fn["params"]):
                if p.get("slot") == slot:
                    return i
        fail("Use the length of an immutable array parameter.")

    if parameter(d) != parameter(pred):
        fail("Use the same input array for both lengths.")


def resolve(file, d, earlier, machine):
    # The compiler preserves the attribute payload but it does not
    # typecheck it as a call. Resolve a single local name here. The
    # reader checks name uniqueness and preserves declaration order.
    resolved = {}
    for key in KEYS:
        if key not in d:
            continue
        marker = d[key]
        name = marker["name"]
        path = marker.get("file", file)

        def fail(why):
            raise Issue(path, marker["span"], "V301", "contract",
                        f"{d['name']} {key} {name}. {why}")

        if key in ("invariant", "step") and d.get("body", {}).get("op") != "fold":
            fail(f"Use [@@vox.{key} p] on a left fold or a private counter loop.")
        body = d.get("body", {})
        if body.get("op") == "search":
            criterion = Search(body["operation"]).marker
            if key not in ("requires", criterion):
                fail(f"Use [@@vox.{criterion} p] for the search condition.")
        elif key in ("first", "test"):
            fail(f"Use [@@vox.{key} p] on a standard immutable array search.")
        if key == "ensures_each":
            if not array(d["output"]) or d.get("body", {}).get("op") not in ("init", "tabulate"):
                fail("Use [@@vox.ensures_each] on a Parallel.init worker or an Iarray traversal.")
        elif key == "ensures" and array(d["output"]):
            fail("Use [@@vox.ensures_each p] to check each result of an array traversal.")
        if key != "requires" and d["check"]:
            fail("Use one result predicate or [@@vox.check].")
        if name not in earlier:
            fail("Define the reference earlier in the implementation." if key == "same_as" else
                 "Define the predicate earlier in the implementation.")
        pred = earlier[name]
        internal = key == "invariant" and path == file
        if d.get("public", True) and not pred.get("public", True) and not internal:
            fail("Export the reference in the signature." if key == "same_as" else
                 "Export the predicate in the signature.")
        resolved[key] = dict(name=name, file=path, span=marker["span"], uid=pred["uid"],
                             arity=pred["arity"])
        if key == "same_as":
            reference(d, pred, fail)
            continue
        if any(k in pred for k in KEYS):
            fail("The predicate needs an unconditional definition.")
        if pred.get("body", {}).get("op") == "search":
            if (key != "requires" or Search(pred["body"]["operation"]) is not Search.ALL
                    or body.get("op") not in ("init", "tabulate")):
                fail("Use Iarray.for_all as the precondition of an array worker.")
            if pred["inputs"] != d["inputs"] or pred["output"] != BOOL:
                fail("A universal check takes the same arguments and returns a Boolean.")
            same_length(d, pred, fail)
            resolved[key]["universal"] = True
        expected = d["inputs"]
        suffix = ""
        if key == "ensures":
            expected = [*expected, d["output"]]
            suffix = " followed by the result"
        elif key in ("first", "test"):
            expected = [*expected, INT]
            suffix = " followed by the position to test"
        elif key == "step":
            expected = [*expected, INT, INT, INT]
            suffix = " followed by the position, old accumulator and new accumulator"
        elif key == "invariant":
            expected = [*expected, INT, INT]
            suffix = " followed by the visited count and accumulator"
        elif key == "ensures_each":
            expected = [*expected, INT, d["output"][2]]
            suffix = " followed by the position and one result"
        # A promise is an application, so the substitution runs
        # only from the predicate to the more specific caller.
        if pred["inputs"] == expected and pred["output"] == BOOL:
            continue
        types = application(pred, expected)
        if types is None or not machine:
            actual = signature(pred["inputs"], pred["output"])
            want = signature(expected, BOOL)
            fail(f"Expected the same arguments{suffix} and a Boolean answer. "
                 f"{name} has type {actual}. This use needs {want}.")
        resolved[key]["types"] = list(types)
    return dict(d, **resolved) if resolved else d


def describe(contracts):
    for name, clauses in contracts.items():
        def show(clause):
            result = clause["name"]
            if "types" in clause:
                result += " [" + ", ".join(map(display, clause["types"])) + "]"
            return result

        yield " ".join([name, *(f"{k} {show(clauses[k])}" for k in KEYS if k in clauses)])


def summary(declarations):
    return {d["name"]: {key: d[key] for key in KEYS if key in d}
            for d in declarations if any(key in d for key in KEYS)}
