"""Every private write agrees with a separately verified original."""
import unittest

import derive
from diagnostics import Issue
from machine_example import publication, owned_range
from machine_goal import Goal
from test_fill import COPY as SERIAL, STORE
from test_parallel import ParallelCase, TEMPLATE
from test_reference import DIRECT, SAME, pooled
from test_slices import COPY, POOL


def compare(program, name="copy"):
    return "let " + name + program.split("let copy", 1)[1].split("[@@")[0] + SAME


FIXED = compare(COPY)
DYNAMIC = compare(POOL).replace("pool (xs", "pool ~jobs ~grain (xs").replace(
    "~jobs:8 ~grain:3", "~jobs ~grain")


class Replacement(ParallelCase):
    source = COPY

    def test_every_form_retains_the_original(self):
        worker = TEMPLATE + SAME
        for ranges in (FIXED, DYNAMIC):
            for init in (worker, pooled(worker)):
                with self.subTest(ranges=ranges, init=init):
                    mod = self.program(DIRECT + ranges + init + compare(SERIAL, "serial"))
                    bundle = mod.prove(None, derive.Budget(4096))
                    code = bundle["Code.antt"].decode()
                    rules = bundle["Code/Reference.antt"].decode()
                    self.assertEqual(rules.count("use vox.Code.Parallel"), 1)
                    self.assertEqual("Parallel.AllSlices" in rules, ranges == DYNAMIC)
                    self.assertEqual("Parallel.AllSettings" in rules, init != worker)
                    for name, claim in (("copy", "AllSlices" if ranges == DYNAMIC else "Slices"),
                                        ("transform", "Verified" if init == worker else "AllSettings"),
                                        ("serial", "Filled")):
                        fn = mod.functions[name][0]
                        goal = Goal(fn, mod.target)
                        self.assertIn(f'"vox.Code.Reference.{claim}"', goal.expected)
                        self.assertIn('"vox.Code.direct"', goal.expected)
                        self.assertIn(f"Reference.{claim} ({name} ", code)
                        self.assertIn(" (direct lo₀ hi₀", goal.result)
                        self.assertEqual(goal.manual()["template"].count("?"), 1)

    def test_compare_with_serial_fill_and_reject_a_broken_link(self):
        for source in (FIXED, DYNAMIC):
            chain = DIRECT + compare(SERIAL, "serial") + source.replace("same_as direct", "same_as serial")
            mod = self.program(chain)
            code = mod.prove(None, derive.Budget(4096))["Code.antt"].decode()
            self.assertIn("Reference.fill (serial", code)
            goals = mod.model()["goals"]
            self.assertIn("Reference.agrees (serial", goals["copy"]["goal"])
            self.assertIn("Reference.agrees (direct", goals["serial"]["goal"])
            with self.assertRaises(Issue) as failed:
                self.program(chain.replace(STORE, "out.(i) <- 0", 1)).prove(None, derive.Budget(4096))
            self.assertEqual(failed.exception.detail["fault"]["reference"], "direct")

    def test_labels_are_never_data_arguments(self):
        for original in (FIXED, DYNAMIC):
            wrong = original.replace(STORE, "out.(i) <- if i < 3 then Iarray.get xs i else 0")
            mod = self.program(DIRECT + wrong)
            with self.assertRaises(Issue) as failed:
                mod.prove(None, derive.Budget(4096))
            detail = failed.exception.detail
            self.assertEqual(len(detail["inputs"]), 1)
            self.assertEqual(detail["inputs"][0]["length"], 4)
            self.assertEqual(detail["fault"]["position"], 3)
            grain = detail.get("settings", {}).get("grain", 3)
            self.assertEqual(detail["range"], dict(start=3, stop=4, index=3 // grain))
            self.assertEqual(detail["range"], owned_range(3, 4, grain))
            _, actual, first = publication(mod, mod.functions["copy"][0], detail)
            self.assertEqual(actual, dict(value=0))
            self.assertEqual(first, dict(position=3, reference=detail["fault"]["expected"], worker=0))

    def test_data_length_guard_and_alias(self):
        for source in (DYNAMIC, FIXED):
            guard = "let ok (a : int iarray) = Iarray.length a > 0\n"
            use = "[@@vox.requires ok]\n"
            self.program(guard + DIRECT + use + source + use).prove(None, derive.Budget(4096))
            with self.assertRaisesRegex(Issue, "same precondition"):
                self.program(guard + DIRECT + use + source)
            with self.assertRaisesRegex(Issue, "same input array"):
                self.program(DIRECT.replace(") =", ") (_ : int iarray) =") +
                             source.replace("(xs :", "(_ : int iarray) (xs :"))
            with self.assertRaisesRegex(Issue, "direct traversal"):
                self.program(DIRECT + source + compare(SERIAL, "serial").replace("same_as direct",
                                                                                "same_as copy"))
            with self.assertRaises(Issue):
                self.program(DIRECT + source.replace("Iarray.get xs i", "out.(i)"))

    def test_both_sides_must_return(self):
        for code, kind in [("Iarray.get xs (i+1)", "bounds"), ("1 + Iarray.get xs i", "overflow")]:
            with self.assertRaises(Issue) as failed:
                bad = DYNAMIC.replace("Iarray.get xs i", code)
                self.program(DIRECT + bad).prove(None, derive.Budget(4096))
            self.assertEqual(failed.exception.detail["fault"]["kind"], kind)


if __name__ == "__main__":
    unittest.main()
