"""Decode typed TypeSec tables into finite AnTT equations.

All terms passing from a capture into proof text come from the closed
vocabulary below. The editor's reference function is for diagnostics
only. AnTT checks the emitted answers against its own specification.
"""
from itertools import product

from diagnostics import Issue
from units import VERIFIED

BITS = ("false", "true")
LEVELS = ("Public", "Internal", "Sensitive", "Secret")
REASONS = ("Outside", "Quarantined", "Invalid", "Expired", "Denied", "Visible")
ACTIONS = ("Suppress", "Redact", "Reveal")
DOMAINS = {
    "labels": ((LEVELS, LEVELS), (BITS, LEVELS)),
    "verdict": ((BITS,) * 5, (REASONS,)),
    "disclosure": ((BITS, BITS), (ACTIONS,)),
}
# Each change also gets retyped as an OxCaml edit. The separate kernel
# rejection must be about the corresponding semantic theorem.
CHANGES = (
    ("labels_ok", "labels", ("Secret", "Public"), ("false", "Secret"), ("true", "Secret")),
    ("verdict_ok", "verdict", ("true", "false", "true", "false", "true"),
     ("Quarantined",), ("Visible",)),
    ("disclosure_ok", "disclosure", ("false", "false"), ("Suppress",), ("Redact",)),
)


def checked(name, answers, outputs):
    if not isinstance(answers, list) or not all(
            v in options for v, options in zip(answers, outputs, strict=True)):
        raise ValueError(f"unexpected constructor in {name}")
    return answers


def decode(report):
    tables = report["tables"]
    if set(tables) != set(DOMAINS):
        raise ValueError("expected exactly three policy tables")
    result = {}
    for name, (inputs, outputs) in DOMAINS.items():
        rows = tables[name]["rows"]
        result[name] = []
        for values, row in zip(product(*inputs), rows, strict=True):
            if row["inputs"] != list(values):
                raise ValueError(f"wrong {name} inputs for {values}")
            result[name].append(checked(name, row["outputs"], outputs))
    return result


def term(atom):
    return atom if atom in BITS else "ts" + atom


def equation(name, values, answers):
    answer = ", ".join(map(term, answers))
    if len(answers) > 1:
        answer = f"({answer})"
    return f"{name}Table {' '.join(map(term, values))} = {answer}"


def equations(data):
    # Validate even when called on a plain JSON model during replay.
    if set(data) != set(DOMAINS):
        raise ValueError("wrong policy schema")
    for name, (inputs, outputs) in DOMAINS.items():
        lines, cases = [], []
        for args, answers in zip(product(*inputs), data[name], strict=True):
            lines.append(equation(name, args, checked(name, answers, outputs)))
            # Exhaustive reduction. The arguments alone determine these
            # proof cases. A wrong output makes refl fail in the kernel.
            cases.append(f"{name}_ok {' '.join(map(term, args))} = refl")
        yield "@" + name.upper() + "@", "\n".join(lines)
        yield "@" + name.upper() + "_PROOF@", "\n".join(cases)


def expected(name, args):
    if name == "labels":
        a, b = args
        within = LEVELS.index(a) <= LEVELS.index(b)
        return [BITS[within], b if within else a]
    if name == "verdict":
        for reason, bit, yes in zip(REASONS[:-1], args, ("true",) * 3 + ("false", "true"),
                                    strict=True):
            if bit != yes:
                return [reason]
        return ["Visible"]
    within, report = args
    return ["Reveal" if within == "true" else "Redact" if report == "true" else "Suppress"]


def counterexample(report):
    for name, answers in decode(report).items():
        for row, answer in zip(report["tables"][name]["rows"], answers, strict=True):
            args = row["inputs"]
            want = expected(name, args)
            if want != answer:
                return Issue(VERIFIED.source, row["span"], "V103", "counterexample",
                             f"{name}({', '.join(args)}) returned {', '.join(answer)}. "
                             f"Expected {', '.join(want)}.",
                             function=name, inputs=args, actual=answer, expected=want)
    return None
