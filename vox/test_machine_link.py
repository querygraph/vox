"""Resolve machine operations across files and keep both names in evidence."""
from copy import deepcopy
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

import capture
from diagnostics import Issue
import module_api
import module_build
import module_project

COUNTER = """let room x = x < max_int
let advanced (x : int) y = x < y
let step (x : int) = x + 1
"""
COUNTER_API = """val room : int -> bool
val advanced : int -> int -> bool
val step : int -> int [@@vox.requires room] [@@vox.ensures advanced]
"""
CLIENT = """let room x = x <= max_int
let advance x = if Counter.room x then Counter.step x else x
let forward x = advance x >= x [@@vox.check]
"""
ARRAY = """let inside xs i = i >= 0 && i < Iarray.length xs
let read xs i = Iarray.get xs i
"""
ARRAY_API = """val inside : 'a iarray -> int -> bool
val read : 'a iarray -> int -> 'a [@@vox.requires inside]
"""


class Pairs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.inspector = SimpleNamespace(
            tool=(capture.OUT / "native/vox/inspect.exe").resolve(), inputs=None,
            config=module_build.compiler_info(module_build.native()),
            digest=lambda path: capture.digest(path.read_bytes()))

    def build(self, source=CLIENT, dependency=COUNTER, signature=COUNTER_API):
        self.project = module_project.Project(Path("counter_client.ml"), Path("counter.ml"))
        self.files = {"source/counter_client.ml": source.encode(),
                      "source/counter.ml": dependency.encode(), "source/counter.mli": signature.encode()}
        with tempfile.TemporaryDirectory(prefix="vox-link-") as folder:
            report, _ = self.project.compile(Path(folder), self.files, inspector=self.inspector)
        return report

    def proof(self, report):
        return self.project.proof(self.files, report, 4096)

    def test_bindings(self):
        report = self.build()
        model = self.project.preview(report, 0)
        self.assertIn("Provider.Code.room", model["code"])
        self.assertIn("Contract.require (Provider.Code.room", model["code"])
        self.assertEqual([d["name"] for d in model["dependency"]["operations"]], ["room", "step"])
        proof = self.proof(report)
        code = proof.files["Provider/Code.antt"].decode()
        self.assertIn("Contract.given", code)
        self.assertIn("Contract.returns", code)
        self.assertIn("Provider.Code.contract_step", proof.targets)
        self.assertIn("Code.check_forward", proof.targets)
        self.assertIn(b"vox.Provider.Code.Machine", proof.files["Provider/Code/Contract.antt"])
        self.assertEqual("vox-machine-link-1", proof.fields("log")["format"])
        self.assertEqual(model["dependency"], proof.fields("log")["dependency"])

    def test_identity(self):
        record = self.build()
        for key in ("imports", "interfaces"):
            report = deepcopy(record)
            report[key]["Counter"] = "different"
            with self.assertRaisesRegex(ValueError, "must import"):
                self.proof(report)
        for key, value, code in [("uid", "different", "V301"), ("unit", "Wrong", "V301"),
                                 ("type", ["data", "int"], "V201")]:
            report = deepcopy(record)
            item = next(module_api.imports(report["declarations"]))
            self.assertEqual(item["name"], "room")
            item[key] = value
            with self.assertRaises(Issue) as problem:
                self.proof(report)
            self.assertEqual(problem.exception.code, code)

    def test_guard_belongs_to_library(self):
        report = self.build(CLIENT.replace("Counter.room", "room"))
        with self.assertRaises(Issue) as failure:
            self.proof(report)
        issue = failure.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(issue.detail["fault"]["unit"], "Counter")
        self.assertEqual(issue.detail["fault"]["predicate"], "room")
        self.assertEqual(issue.detail["inputs"], [issue.detail["target"]["maximum"]])

    def test_provider_fails_first(self):
        report = self.build(dependency=COUNTER.replace("= x + 1", "= x"))
        with self.assertRaises(Issue) as failure:
            self.proof(report)
        issue = failure.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(str(issue.path), "counter.ml")
        self.assertEqual(issue.detail["fault"]["predicate"], "advanced")

    def test_private_name_does_not_capture(self):
        report = self.build(dependency=COUNTER.replace("let room x = x < max_int",
                                                       "let advance n = n < max_int\nlet room x = advance x"))
        proof = self.proof(report)
        self.assertIn("Provider.Code.safe_advance", proof.targets)
        self.assertIn("Code.safe_advance", proof.targets)

    def test_two_instances(self):
        text = """let read xs i = if Counter.inside xs i then Some (Counter.read xs i) else None
let first (xs : int iarray) = read xs 0
let enabled (xs : bool iarray) = read xs 0
"""
        report = self.build(text, ARRAY, ARRAY_API)
        proof = self.proof(report)
        self.assertIn(b"Provider.Code.read {A", proof.files["Code.antt"])
        self.assertIn("Code.safe_first", proof.targets)
        self.assertIn("Code.safe_enabled", proof.targets)

    def test_share_only_the_right_proof(self):
        report = self.build()
        self.files["source/counter.antt"] = b"proof_step : Code.Goal_step\nproof_step = ?\n"
        self.files["source/counter_client.antt"] = b"proof_room : Code.Goal_room\nproof_room = ?\n"
        package = self.proof(report)
        self.assertIn("Provider.proof_step", package.targets)
        self.assertIn("proof_room", package.targets)
        self.assertEqual({"Provider.proof_step", "proof_room"}, set(package.fields("x")["written"]))
        self.assertTrue(package.files["Provider.antt"].endswith(self.files["source/counter.antt"]))
        self.assertTrue(package.files["Lib.antt"].endswith(self.files["source/counter_client.antt"]))
        other = package.arithmetic.provider
        for symbol in ('"vox.Code.Goal_step"', '"Prim.Unit" → "vox.Provider.Code.Goal_step"'):
            targets = {name: fn for name, fn in other.automatic.items() if fn != "step"}
            targets = {"proof_step": "step", **targets}
            with self.assertRaisesRegex(ValueError, "exactly the generated type"):
                other.audit(targets, {"proof_step": symbol}, "Provider.Code")

    def test_provider_contract_law(self):
        report = self.build(signature=COUNTER_API + "[@@vox.law]\n")
        with self.assertRaisesRegex(Issue, "requires law_step"):
            self.proof(report)
        self.assertEqual(self.project.preview(report, 0)["required"], ["Provider.law_step"])

    def test_target_and_limits(self):
        report = self.build()
        wrong = deepcopy(report)
        wrong["arrayLimit"] -= 1
        with self.assertRaisesRegex(ValueError, "different native targets"):
            self.proof(wrong)
        with self.assertRaises(Issue) as limit:
            self.project.proof(self.files, report, 1)
        self.assertEqual(limit.exception.code, "V402")
        self.assertIn("advance", self.project.preview(report, 0, goals_only=True)["goals"])

    def test_propagate_linear_bounds(self):
        impl = "let room x = x <= max_int - 5\nlet more x = x + 5"
        api = "val room : int -> bool\nval more : int -> int [@@vox.requires room]"
        text = "let f x = if Counter.room x then Counter.more x else x"
        report = self.build(text, impl, api)
        package = self.proof(report)
        for prefix in ("", "Provider/"):
            self.assertIn(b"magnitude5", package.files[prefix + "Code/Digits.antt"])
        self.assertIn(b"pub block", package.files["Provider/Code/Digits.antt"])
        client = package.files["Code/Digits.antt"]
        self.assertNotIn(b"pub block", client)
        self.assertIn(b"from vox.Provider.Code.Digits use twice", client)


if __name__ == "__main__":
    unittest.main()
