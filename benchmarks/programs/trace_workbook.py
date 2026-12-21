"""Count preparation and proof runs independently of the timed workbook trials."""
import argparse
from collections import Counter
from contextlib import ExitStack
from functools import wraps
from pathlib import Path
import tempfile
from threading import Lock
from unittest.mock import patch

import file_check
import module_build
import parallel_runtime
import project_build
import replay
from workbook_cost import TARGETS, assemble, audit, validate


def trace(folder, jobs, reference):
    """Exercise a fresh project and a complete reuse with the real proof tools."""
    calls = Counter()
    lock = Lock()

    def count(name, function):
        @wraps(function)
        def run(*args, **kwargs):
            result = function(*args, **kwargs)
            with lock:
                calls[name] += 1
            return result
        return run

    with ExitStack() as stack:
        for label, owner, name in (("reader", module_build, "reader"),
                                   ("scheduler", parallel_runtime, "build"),
                                   ("kernel_pair", replay, "kernel_run")):
            stack.enter_context(patch.object(owner, name, count(label, getattr(owner, name))))
        expected = Counter(reader=44 if reference else 1, scheduler=17 if reference else 1,
                           kernel_pair=len(TARGETS))
        identity = None
        for phase, builds in (("cold", TARGETS), ("repeat", [])):
            result = file_check.project(folder, 4096, jobs)
            targets = validate(file_check.summary(result["checks"]), builds)
            current = audit(targets, project_build.verify(folder, None))
            if identity is not None and identity != current:
                raise ValueError("different evidence on reuse")
            identity = current
            print(phase, dict(calls), flush=True)
            if calls != expected:
                raise ValueError(f"expected {expected} on {phase}")
            calls.clear()
            expected.clear()
    print("Driver", identity[0], "evidence", identity[1])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--reference", action="store_true",
                        help="expect the counts of the original workbook driver")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="vox-count-") as tmp:
        root = Path(tmp).resolve() / "book"
        assemble(root)
        trace(root, options.jobs, options.reference)
