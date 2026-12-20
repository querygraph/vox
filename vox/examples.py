"""The same edits drive human diagnostics and compiled regression tests."""
from units import replace_once

CHANGES = {
    "overflow": ("1 + (n-1) / grain", "(n + grain - 1) / grain"),
    "underflow": ("if n = 0 then 0 else 1 +", "1 +"),
    "tail": ("min grain (n - start)", "min grain (n - start) - 1"),
}


FIRST_EDITS = {
    "miss": ("None -> scan left rev tail", "None -> scan (left - 1) rev tail"),
    "hit": ("Some hit -> scan (left - 1)", "Some hit -> scan left"),
    "keep": ("(hit :: rev)", "rev"),
    "full": ("0 then List.rev rev", "0 then rev"),
    "empty": ("[] -> List.rev rev", "[] -> rev"),
}
FIRST_EXAMPLES = {"first-" + key: edit for key, edit in FIRST_EDITS.items()}


def apply(source, text, name):
    if name in FIRST_EXAMPLES:
        if source.name != "first.ml":
            raise ValueError("first selection examples require first.ml")
        return replace_once(source, text, *FIRST_EXAMPLES[name])
    if source.name != "parallel.ml":
        raise ValueError("arithmetic examples require parallel.ml")
    return replace_once(source, text, *CHANGES[name])
