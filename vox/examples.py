"""The same edits drive human diagnostics and compiled regression tests."""
from units import replace_once

CHANGES = {
    "overflow": ("1 + (n-1) / grain", "(n + grain - 1) / grain"),
    "underflow": ("if n = 0 then 0 else 1 +", "1 +"),
    "tail": ("min grain (n - start)", "min grain (n - start) - 1"),
}


def apply(source, text, name):
    return replace_once(source, text, *CHANGES[name])
