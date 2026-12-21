"""A number in an immutable value can be compared without doing arithmetic."""
from copy import deepcopy
import unittest

import data_example
import data_integer
from diagnostics import Issue
import lower
import machine_types
import module_project
from test_programs import Capture

METER = """type reading = { station : int; level : int }
let clamp x = if x.level < 0 then { x with level = 0 } else x
let clean x = (clamp x).level >= 0 [@@vox.check]
"""


class Integers(Capture):
    def model(self, source, limit=128):
        project = module_project.Project(self.file)
        report = dict(declarations=self.inspect(source), intBits=31, arrayLimit=4000)
        return project.preview(report, limit)

    def test_all_signed_inputs(self):
        result = self.model(METER, 9)
        code = result["code"]
        self.assertEqual(result["automatic"], {"Code.check_clean": "clean"})
        self.assertIn("Make_reading : ℤ → ℤ → reading", code)
        self.assertIn("orderInt₀ true false false", code)
        self.assertIn("orderInt₀ false true true", code)
        self.assertEqual(code.count("check_clean (Make_reading"), 9)
        with self.assertRaises(Issue) as bad:
            self.model(METER, 8)
        self.assertEqual(bad.exception.code, "V402")

    def test_probe(self):
        rows = [row for _, row in data_example.calls("Meter", self.inspect(METER))]
        self.assertEqual(len(rows), 25)
        self.assertTrue(any("station = min_int" in r[0] and "level = max_int" in r[0] for r in rows))

    def test_no_discarded_arithmetic(self):
        for expr in ("x.level + 1", "x.level - 1", "-x.level", "Iarray.get xs 0"):
            args = "x" if not expr.startswith("Iarray") else "x xs"
            code = METER + f"let f {args} = let _ = {expr} in x.station\n"
            with self.subTest(expr=expr):
                project = module_project.Project(self.file)
                report = dict(declarations=self.inspect(code), intBits=31, arrayLimit=4000)
                with self.assertRaises(Issue) as failure:
                    project.proof({}, report, 128)
                self.assertEqual(failure.exception.code, "V110")
                with self.assertRaisesRegex(Issue, "safety obligations"):
                    lower.render(self.file.name, self.inspect(code))

    def test_scalars_stay_checked(self):
        result = self.model(METER + "let test n = n < 0\n")
        self.assertEqual(result["groups"], dict(machine=["test"], data=["clamp", "clean"]))
        self.assertEqual(result["automatic"]["Code.safe_test"], "test")
        self.assertNotIn("from std.Int use ℤ, pos as pos₀, negsuc", result["code"])
        code = METER + "let larger n = n + 1\nlet update r = larger r.level"
        self.assertEqual(self.model(code)["groups"]["machine"], ["larger", "update"])

    def test_limits(self):
        lo = -(1 << 62)
        self.assertLess(len(data_integer.number(lo)), 1600)
        self.assertTrue(data_integer.number(lo).startswith("(negsuc₀ "))
        self.assertEqual(data_integer.number(-1), "(negsuc₀ zero₀)")
        self.assertEqual(data_integer.number(1), "(pos₀ (suc₀ zero₀))")
        self.assertEqual(data_integer.number(0), "(pos₀ zero₀)")

    def test_comparison_types(self):
        body = self.inspect(METER)
        cmp = body[-1]["body"]
        for key, value in (("name", "+?"), ("type", machine_types.INT)):
            with self.subTest(key=key):
                broken = deepcopy(body)
                broken[-1]["body"][key] = value
                with self.assertRaises(Issue):
                    lower.render(self.file.name, broken)
        cmp["args"][1]["value"] = False
        with self.assertRaisesRegex(Issue, "literal"):
            lower.render(self.file.name, body)

    def test_recursive_data(self):
        source = """let rec nonnegative = function
  | [] -> true
  | n :: ns -> n >= 0 && nonnegative ns
let rec filter = function
  | [] -> []
  | n :: ns -> if n < 0 then filter ns else n :: filter ns
let ok ns = nonnegative (filter ns) [@@vox.check]
"""
        proof = self.model(source)["code"]
        self.assertIn("List ℤ", proof)
        self.assertIn("negsuc₀", proof)
        self.assertIn("suc₀", proof)
        self.assertIn("Prim.simp", proof)

    def test_precondition(self):
        code = METER + """let present x = x.level >= 0
let sample x = x.level [@@vox.requires present]
let read x = if present x then sample x else 0
"""
        result = self.model(code)
        self.assertEqual(result["automatic"]["Code.calls_read"], "read")
        self.assertIn("admit₀read", result["code"])


if __name__ == "__main__":
    unittest.main()
