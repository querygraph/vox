"""A record expression binds each supplied field and checks every integer."""
from copy import deepcopy
import unittest

from diagnostics import Issue
import module_project
from test_programs import Capture

SOURCE = """type quota = { used : int; limit : int; paused : bool }
let open_slot q = not q.paused && q.used < q.limit
let correct q result =
  result.limit = q.limit && result.paused = q.paused &&
  if open_slot q then result.used = q.used + 1 else result.used = q.used
let reserve q = if open_slot q then { q with used = q.used + 1 } else q
[@@vox.ensures correct]
"""


class Results(Capture):
    def compile(self, source):
        return module_project.Project(self.file), dict(
            declarations=self.inspect(source), intBits=31, arrayLimit=1024)

    def proof(self, code):
        project, report = self.compile(code)
        return project.proof({}, report, 4096)

    def failure(self, code, kind):
        with self.assertRaises(Issue) as error:
            self.proof(code)
        self.assertEqual(error.exception.code, "V110")
        self.assertEqual(error.exception.detail["fault"]["kind"], kind)
        return error.exception.detail

    def test_update(self):
        project, report = self.compile(SOURCE)
        model = project.preview(report, 4096)
        self.assertIn("fits₀quota", model["goals"]["reserve"]["goal"])
        self.assertIn("Contract.returns", model["goals"]["reserve"]["goal"])
        self.assertIn("Machine.Fits low₀ high₀ (field₀quota row₀)", model["code"])
        self.assertIn("Machine.Fits low₀ high₀ (field₁quota row₀)", model["code"])
        self.assertNotIn("Machine.Fits low₀ high₀ (field₂quota row₀)", model["code"])
        self.assertIn("Code.contract_reserve", project.proof({}, report, 4096).targets)

    def test_field_order(self):
        proof = self.proof(SOURCE + """let empty limit = { paused = false; limit; used = 0 }
let first n = let q = empty n in reserve q
let visible n = (first n).limit = n [@@vox.check]
""")
        self.assertIn("Code.check_visible", proof.targets)

    def test_missing_change(self):
        failure = self.failure(SOURCE.replace("{ q with used = q.used + 1 }", "q"),
                               "postcondition")
        self.assertEqual(failure["observed"]["value"], failure["inputs"][0])

    def test_still_checked_when_discarded(self):
        code = SOURCE + """let bad q =
  let _ = {q with used = q.used + 1} in q.limit
"""
        failure = self.failure(code, "overflow")
        self.assertEqual(failure["inputs"][0]["fields"]["used"], 2 ** 30 - 1)

    def test_kept_fields_and_new_base(self):
        proof = self.proof(SOURCE + """
let halt q = { (reserve q) with paused = true }
let frozen q = (halt q).paused [@@vox.check]
""")
        self.assertIn("Code.check_frozen", proof.targets)

    def test_wrong_initializer_type(self):
        project, report = self.compile(SOURCE)
        copy = deepcopy(report)
        change = copy["declarations"][-1]["body"]["args"][1]
        change["args"][0]["type"] = ["data", "bool"]
        with self.assertRaises(Issue):
            project.preview(copy, 4096)

    def test_one_field_result(self):
        code = """type cursor = { current : int }
let advance c =
  if c.current = max_int then c else { current = c.current + 1 }
"""
        self.assertIn("Code.safe_advance", self.proof(code).targets)


if __name__ == "__main__":
    unittest.main()
