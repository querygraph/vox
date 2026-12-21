"""Type-aware partitioning inside one immutable OxCaml compilation unit."""
import unittest

from diagnostics import Issue
import module_project
from test_programs import Capture


DATA = """type phase = Waiting | Running | Finished
let start = function Waiting -> Running | state -> state
let stable x = start (start x) = start x [@@vox.check]
"""

STEP = """let positive n = n > 0
let step x = x - 1 [@@vox.requires positive]
let advance x = if positive x then step x else 0
"""


class Units(Capture):
    def compile(self, source):
        project = module_project.Project(self.file)
        report = dict(declarations=self.inspect(source), intBits=31, arrayLimit=4000)
        return project, report

    def model(self, source, limit=128, manual=()):
        project, report = self.compile(source)
        return project.preview(report, limit, manual=manual)

    def proof(self, source, text=b"", limit=128):
        project, report = self.compile(source)
        files = {"source/" + self.file.with_suffix(".antt").name: text} if text else {}
        return project.proof(files, report, limit)

    def test_models(self):
        result = self.model(DATA + STEP)
        self.assertEqual(result["groups"], {"machine": ["positive", "step", "advance"],
                                            "data": ["start", "stable"]})
        self.assertEqual(set(result["automatic"]), {"Code.safe_positive", "Code.contract_step",
                                                    "Code.safe_advance", "Code.check_stable"})
        self.assertIn("0", result["goals"]["stable"]["goal"])
        self.assertIn("Contract.given", result["goals"]["step"]["goal"])
        self.assertEqual(result["contracts"]["step"]["requires"]["name"], "positive")
        code = self.proof(STEP + DATA)
        self.assertIn(b"pub check_stable", code.files["Code.antt"])
        self.assertIn(b"pub contract_step", code.files["Code.antt"])
        self.assertEqual(code.fields("")["format"], "vox-mixed-1")

    def test_plain_models_keep_their_format(self):
        self.assertEqual(self.proof(STEP).fields("")["format"], "vox-machine-1")
        self.assertEqual(self.proof(DATA).fields("")["format"], "vox-module-1")
        self.assertNotIn("groups", self.model(STEP))
        self.assertNotIn("groups", self.model(DATA))

    def test_references(self):
        source = """let same x = x
let apply f x = f x
let lift x = apply same x
let turn n = if n = 0 then same true else false
"""
        with self.assertRaisesRegex(Issue, "independent"):
            self.model(source)
        # A type variable is harmless until a machine use of this
        # function would also reach a caller using a list.
        with self.assertRaisesRegex(Issue, "independent"):
            self.model("let same x = x\nlet size n = same (n + 1)\nlet single x = same [x]")

    def test_closure(self):
        source = """let negate x = not x
let check x = negate x
let gate x = check x
let active n = gate (n = 0)
let use_gate a = if check a then true else false
"""
        result = self.model(DATA + source)
        self.assertEqual(result["groups"]["machine"],
                         ["negate", "check", "gate", "active", "use_gate"])

    def test_conditions(self):
        source = """let ready = function [] -> false | _ :: _ -> true
let first = function [] -> None | x :: _ -> Some x [@@vox.requires ready]
let peek xs = if ready xs then first xs else None
let map f x = f x
"""
        result = self.model(STEP + source)
        self.assertEqual(set(result["contracts"]), {"step", "first"})
        self.assertIn("Code.calls_peek", result["automatic"])
        self.assertEqual(result["callSites"]["peek"][0]["requires"], "ready")
        self.assertEqual(result["callbacks"]["map"]["positions"], [1])

    def test_both_manual(self):
        source = DATA + STEP
        text = b"proof_stable : Code.Goal_stable\nproof_step : Code.Goal_step\n"
        proof = self.proof(source, text)
        self.assertEqual(set(proof.targets), {"Code.safe_positive", "Code.safe_advance",
                                              "proof_step", "proof_stable"})
        written = proof.fields("")["written"]
        self.assertEqual(set(written), {"proof_stable", "proof_step"})
        self.assertIn("Goal_step", written["proof_step"])
        self.assertIn("Goal_stable", written["proof_stable"])
        self.assertNotIn(b"pub check_stable", proof.files["Code.antt"])

    def test_budget(self):
        project, report = self.compile(STEP + DATA)
        with self.assertRaises(Issue) as failure:
            project.preview(report, 2)
        self.assertEqual(failure.exception.code, "V402")
        result = project.preview(report, 0, goals_only=True)
        self.assertIn("step", result["goals"])
        self.assertIn("stable", result["goals"])
        with self.assertRaises(Issue) as failure:
            self.proof(DATA + STEP, limit=3)
        self.assertEqual(failure.exception.code, "V402")

    def test_cannot_drop_arithmetic(self):
        with self.assertRaises(Issue) as failure:
            self.proof(DATA + "let risky x = let _ = x + 1 in true")
        self.assertEqual(failure.exception.code, "V110")
        with self.assertRaisesRegex(Issue, "type declarations"):
            self.model("type item = { value : int iarray }\nlet get x = x.value")

    def test_name_conflicts(self):
        with self.assertRaisesRegex(Issue, "name"):
            self.model(DATA + "let check_stable n = n > 0")
        with self.assertRaisesRegex(Issue, "name"):
            self.model(STEP + DATA + "let safe_advance x = [x]")


if __name__ == "__main__":
    unittest.main()
