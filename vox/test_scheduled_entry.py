"""A validation failure precedes the initializer's dynamic setting checks."""
import unittest

import derive
from diagnostics import Issue
from test_admission import PUBLIC
from test_parallel import ParallelCase


def configured(keys, pool):
    params = "".join(" ~" + k for k in keys)
    schedule = " ~pool" if pool else ""
    for key, number in (("jobs", 4), ("grain", 8)):
        schedule += " ~" + key + ("" if key in keys else ":" + str(number))
    formal = " pool" if pool else ""
    actual = " workers" if pool else ""
    labels = "".join(" ~" + k for k in reversed(keys))
    return (PUBLIC.replace("let step ", "let step" + formal + params + " ")
            .replace(" ~jobs:4 ~grain:8", schedule)
            .replace("let run ", "let run" + actual + params + " ")
            .replace("Some (step xs)", "Some (step" + actual + labels + " xs)"))


class Settings(ParallelCase):
    def test_checked_order_and_arguments(self):
        for keys in (("jobs",), ("grain",), ("jobs", "grain")):
            for pool in (False, True):
                with self.subTest(keys=keys, pool=pool):
                    program = self.program(configured(keys, pool))
                    model = program.model()
                    call = model["entryPoints"]["run"]
                    self.assertEqual(call["arguments"], [len(keys) + int(pool)])
                    self.assertEqual("pool" in call, pool)
                    for index, key in enumerate(keys, start=int(pool)):
                        self.assertEqual(call[key]["parameter"], index)
                        self.assertEqual(call[key]["slot"], index)
                        self.assertEqual(call[key]["name"], key)
                    self.assertIn("Parallel.Configured (run", model["goals"]["run"]["goal"])
                    code = program.prove(None, derive.Budget(4096))["Code.antt"].decode()
                    self.assertIn("Parallel.configure (run", code)
                    self.assertIn("(contract_step lo₀ hi₀", code)
                    self.assertIn("AllSettings", code)
                    self.assertIn("Entry.Dispatch", model["support"]["Code/Parallel.antt"])

    def test_disallow_changed_settings(self):
        src = configured(("jobs", "grain"), True)
        old = "Some (step workers ~grain ~jobs xs)"
        for bad in ("~grain ~jobs:(jobs + 1)", "~grain ~jobs:grain", "~grain:jobs ~jobs:grain",
                    "~grain:1 ~jobs", "~grain:(let g = grain in g) ~jobs"):
            with self.subTest(bad=bad), self.assertRaises(Issue):
                self.program(src.replace(old, "Some (step workers " + bad + " xs)"))

    def test_names_can_differ(self):
        source = configured(("jobs",), False)
        src = source.replace("let run ~jobs ", "let run ~jobs:n ").replace("Some (step ~jobs ", "Some (step ~jobs:n ")
        route = self.program(src).model()["entryPoints"]["run"]
        self.assertEqual(route["jobs"]["name"], "n")

    def test_settings_cannot_flow_into_the_guard(self):
        src = configured(("jobs",), False)
        bad = src.replace("if valid xs", "if jobs > 0 && valid xs")
        with self.assertRaises(Issue):
            self.program(bad)

    def test_unchanged_legacy_callers(self):
        for keys in (("grain",), ("jobs", "grain")):
            dynamic = configured(keys, False)
            other = dynamic[dynamic.index("let step"):].replace("step", "work").replace("run", "again")
            code = self.program(PUBLIC + other).prove(None, derive.Budget(4096))["Code.antt"].decode()
            self.assertIn("Parallel.admit (run", code)
            self.assertIn("Parallel.configure (again", code)


if __name__ == "__main__":
    unittest.main()
