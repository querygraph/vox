"""Postconditions on functions that return data."""
import unittest

import data_example
from diagnostics import Issue
import module_api
import module_project
from test_programs import Capture
import user_program


RULE = """let allowed (x : 'a option) (y : 'a option) = match x with
  | None -> (match y with None -> true | Some _ -> false)
  | Some _ -> (match y with None -> false | Some _ -> true)
"""
SOURCE = RULE + "let keep (x : 'a option) = x\n"
SPEC = """val allowed : 'a option -> 'a option -> bool
val keep : 'a option -> 'a option [@@vox.ensures allowed]
"""


class Result(Capture):
    def setup_program(self, source=SOURCE, spec=SPEC):
        report = {}
        if spec:
            report["signature"] = dict(declarations=self.inspect(spec, interface=True))
        report["declarations"] = self.inspect(source)
        return module_project.Project(self.file), report

    def test_results(self):
        project, report = self.setup_program()
        model = project.preview(report, 2)
        source, fn = report["declarations"]
        self.assertNotIn("ensures", fn)
        rule = model["contracts"]["keep"]["ensures"]
        self.assertEqual((rule["name"], rule["uid"], rule["file"]),
                         ("allowed", source["uid"], "user_input.mli"))
        self.assertIn("allowed {A₀ = A₀} p₀ (keep {A₀ = A₀} p₀) ≡ true", model["code"])
        self.assertIn("contract_keep none = refl", model["code"])
        self.assertEqual(model["automatic"], {"Code.contract_keep": "keep"})
        result = project.proof({}, report, 2)
        self.assertEqual(result.fields("")["contracts"], model["contracts"])
        self.assertEqual(result.targets, model["automatic"])

    def test_generated(self):
        project, report = self.setup_program()
        with self.assertRaisesRegex(Issue, "needs 2 cases") as err:
            project.preview(report, 1)
        self.assertEqual(err.exception.path, "user_input.mli")
        model = project.preview(report, 0, goals_only=True)
        goal = model["goals"]["keep"]
        self.assertIn("proof_keep : Code.Goal_keep", goal["template"])
        proof = project.proof({"source/user_input.antt": b"proof_keep : Code.Goal_keep"}, report, 0)
        self.assertEqual(proof.written, {"proof_keep": goal["goal"]})
        proof.audit({"proof_keep": '"vox.Code.Goal_keep"'})
        with self.assertRaisesRegex(ValueError, "exactly"):
            proof.audit({"proof_keep": 'Unit → "vox.Code.Goal_keep"'})

    def test_audit(self):
        project, report = self.setup_program()
        proof = project.proof({}, report, 2)
        text = ('(p : Option Bool) → "std.Path.◌≡◌" {0} "std.Bool.Bool" '
                '("vox.Code.allowed" A p ("vox.Code.keep" A p)) "std.Bool.true"')
        proof.audit({"Code.contract_keep": text})
        for old, new in [("true", "false"), ("allowed", "other"), ("Code.keep", "Code.kept")]:
            with self.subTest(old=old), self.assertRaises(ValueError):
                proof.audit({"Code.contract_keep": text.replace(old, new)})

    def test_witness(self):
        project, report = self.setup_program()
        body = module_api.declarations(self.file.name, report)
        issue = data_example.search(self.file.name, "M", body, lambda _: ["1"])
        self.assertEqual(issue.detail["call"], "M.allowed (Some false) (M.keep (Some false))")
        item, = user_program.case_issues(self.file.name, "contract_keep none = refl",
                                        "different", [body[1]], standalone=True)
        self.assertEqual(item.detail["goal"], "allowed none (keep none)")
        self.assertEqual(item.path, "user_input.mli")

    def test_private(self):
        source = SOURCE.rstrip() + " [@@vox.ensures allowed]\nlet visible x = x"
        project, report = self.setup_program(source, "val visible : 'a -> 'a")
        preview = project.preview(report, 2)
        self.assertEqual(preview["automatic"], {"Code.contract_keep": "keep"})
        self.assertEqual(preview["goals"], {})
        self.assertFalse(list(data_example.calls("U", module_api.declarations(self.file.name, report))))

    def test_unbound(self):
        project, report = self.setup_program(SOURCE, SPEC.splitlines()[1])
        with self.assertRaisesRegex(Issue, "Export the predicate"):
            project.preview(report, 2)

    def test_check_boundary(self):
        for source, error in [
            (SOURCE + "[@@vox.ensures missing]", "earlier"),
            ("let any a b = true\nlet f a = a [@@vox.ensures any]", "same arguments"),
            ("let nonbool x = x\nlet f a = a [@@vox.ensures nonbool]", "Boolean answer"),
            (SOURCE + "[@@vox.ensures allowed] [@@vox.check]", "one result"),
        ]:
            with self.subTest(source=source), self.assertRaisesRegex(Issue, error):
                project, report = self.setup_program(source, None)
                project.preview(report, 2)


if __name__ == "__main__":
    unittest.main()
