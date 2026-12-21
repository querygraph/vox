"""Field provenance, universal bounds, faults and native replay agree."""
from copy import deepcopy
import unittest

from diagnostics import Issue
import module_diagnostic
import module_project
from test_programs import Capture


BAND = """type band = { start : int; stop : int; active : bool }
let allowed r n = r.active && r.start <= n && n < r.stop
let advanced r n y = if allowed r n then y = n + 1 else y = n
let next r n = if allowed r n then n + 1 else n [@@vox.ensures advanced]
"""


class Bands(Capture):
    def compile(self, source, bits=31):
        body = self.inspect(source)
        return module_project.Project(self.file), dict(declarations=body, intBits=bits, arrayLimit=1024)

    def fault(self, code, bits=31):
        project, report = self.compile(code, bits)
        with self.assertRaises(Issue) as failed:
            project.proof({}, report, 4096)
        self.assertEqual(failed.exception.code, "V110")
        return failed.exception.detail

    def test_conditions(self):
        project, report = self.compile(BAND)
        view = project.preview(report, 128)
        self.assertEqual(view["groups"]["machine"], ["allowed", "advanced", "next"])
        statement = view["goals"]["next"]["goal"]
        self.assertIn("(p₀ : band)", statement)
        for i in "₀₁":
            field = "(field" + i + "band p₀)"
            self.assertIn(f"Machine.Le lo₀ {field}", statement)
            self.assertIn(f"Machine.Le {field} hi₀", statement)
        self.assertNotIn("field₂", statement)
        self.assertIn("Contract.returns", statement)
        proof = project.proof({}, report, 4096)
        self.assertEqual(proof.targets["Code.contract_next"], "next")

    def test_wrong_stop(self):
        for bits in (31, 63):
            detail = self.fault(BAND.replace("n < r.stop", "n <= r.stop"), bits)
            maximum = 2 ** (bits - 1) - 1
            r, n, _ = detail["inputs"]
            self.assertEqual(r["fields"]["stop"], maximum)
            self.assertIs(r["fields"]["active"], True)
            self.assertEqual(n, maximum)
            self.assertEqual(detail["fault"]["wrapped"], -maximum - 1)
            self.assertIn("Band.stop", module_diagnostic.literal(r, "Band"))

    def test_bound_is_attached_to_the_right_record(self):
        source = BAND + """let f a b n =
  if allowed a n && b.start <= n then b.stop + 1 else n
"""
        detail = self.fault(source)
        a, b, n = detail["inputs"]
        self.assertTrue(a["fields"]["active"])
        self.assertLess(n, a["fields"]["stop"])
        self.assertEqual(b["fields"]["stop"], 2 ** 30 - 1)

    def test_changed_field_identity(self):
        project, report = self.compile(BAND)
        for field, replacement in [("uid", "changed"), ("index", 1), ("type", ["data", "int"])]:
            changed = deepcopy(report)
            first = changed["declarations"][1]["body"]["args"][0]
            self.assertEqual(first["label"], "active")
            first[field] = replacement
            with self.assertRaises(Issue):
                project.preview(changed, 128)

    def test_monomorphic_only(self):
        code = """type 'a box = { tag : 'a; n : int }
let f r = r.n + 1
"""
        project, report = self.compile(code)
        with self.assertRaises(Issue):
            project.preview(report, 4096)

    def test_multiple_layouts(self):
        code = """type point = { x : int }
type jump = { dx : int }
let advance p j =
  if j.dx = 1 && p.x < max_int then p.x + 1 else p.x
"""
        project, report = self.compile(code)
        result = project.proof({}, report, 128)
        for getter in ("field₀point", "field₀jump"):
            self.assertIn(getter.encode(), result.files["Code.antt"])


if __name__ == "__main__":
    unittest.main()
