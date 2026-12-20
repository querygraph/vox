"""The same universal goal with generated cases and with an authored proof."""
import unittest

import data_example
import diagnostics
import lower
import module_project
from test_programs import Capture
import user_program

FORMS = """type 'a choice = Stop | Keep of 'a | Drop of bool * 'a

let covers = function Stop -> true | Keep _ -> true | Drop (_, _) -> true
[@@vox.check]
let option_tag = function Some _ -> true | None -> true [@@vox.check]
let pair (_, _) = true [@@vox.check]
let spine = function [] -> true | _ :: _ -> true [@@vox.check]
let any _ = true [@@vox.check]
"""


class Data(Capture):
    def test_cases(self):
        rows = self.inspect(FORMS)
        code = lower.render(self.file.name, rows, 9).decode()
        self.assertEqual(code.count(" = refl"), 9)
        self.assertIn("check_covers (Drop v₀x₀ v₀x₁)", code)
        self.assertIn("check_spine (v₀x₀ ∷ v₀x₁)", code)
        self.assertIn("check_pair (v₀x₀, v₀x₁)", code)
        self.assertIn("check_any v₀x₀", code)
        with self.assertRaisesRegex(diagnostics.Issue, "any needs 1 case with 0 remaining"):
            lower.render(self.file.name, rows, 8)
        self.assertIn("Goal_spine", lower.render(self.file.name, rows, 7, manual={"spine"}).decode())
        with self.assertRaisesRegex(diagnostics.Issue, "automatic cases"):
            lower.render(self.file.name, rows, 9, symbolic=False)

    def test_coverage(self):
        rows = self.inspect("""let agree x y (a, b) =
  match x with None -> a || not a | Some _ -> b || not b [@@vox.check]""")
        self.assertEqual(lower.render(self.file.name, rows, 2).count(b" = refl"), 2)
        rows = self.inspect("""let agree (x : 'a list) (y : 'b option) b = b || not b [@@vox.check]""")
        self.assertEqual(lower.render(self.file.name, rows, 8).count(b" = refl"), 8)
        with self.assertRaisesRegex(diagnostics.Issue, "8 cases with 7 remaining"):
            lower.render(self.file.name, rows, 7)

    def test_signature(self):
        api = "val ok : 'a list -> bool [@@vox.check]\nval flip : bool -> bool [@@vox.law]"
        sig = dict(declarations=self.inspect(api, interface=True))
        body = self.inspect("let ok (_ : 'a list) = true\nlet flip b = not b")
        report = dict(declarations=body, signature=sig)
        file = self.file.with_suffix(".antt").name
        content = "proof_ok : Code.Goal_ok\nlaw_flip : ?"
        path = "source/" + file
        project = module_project.Project(self.file)
        with self.assertRaises(diagnostics.Issue) as resource:
            project.proof({}, report, 1)
        self.assertEqual((resource.exception.code, resource.exception.path), ("V402", "user_input.mli"))
        shown = project.preview(report, 0, goals_only=True)
        self.assertFalse(shown["proof"])
        goal = shown["goals"]["ok"]
        self.assertEqual(goal["template"], "proof_ok : Code.Goal_ok\nproof_ok A₀ p₀ = ?\n")
        self.assertIn("Type 1", goal["goal"])
        self.assertIn("List A₀", goal["goal"])
        outcome = project.proof({path: content.encode()}, report, 0)
        self.assertEqual(outcome.targets, {"proof_ok": "ok", "law_flip": "flip"})
        self.assertEqual(outcome.written, {"proof_ok": goal["goal"]})
        self.assertIn(goal["goal"], outcome.files["Code.antt"].decode())
        self.assertNotIn(b"check_ok", outcome.files["Code.antt"])
        for text, msg in [
            ("proof_ok : ?\n", "requires law_flip"),
            (content + "\nproof_ok : ?", "one proof"),
            (content + "\nproof_flip : ?", "no generated obligation"),
            (content + "\nproof_other : ?", "no generated obligation"),
        ]:
            with self.subTest(text=text), self.assertRaisesRegex(diagnostics.Issue, msg):
                project.proof({path: text.encode()}, report, 0)

    def test_exact_checked_type(self):
        goal = '"vox.Code.Goal_ok"'
        targets = {"proof_ok": "ok"}
        user_program.audit(targets, {"proof_ok": goal})
        for wrong in ("", '"vox.Code.Goal_oka"', goal + " → " + goal,
                      "(A : Type 0) → " + goal, '"other.Code.Goal_ok"', '"vox.Code.ok"'):
            with self.subTest(statement=wrong), self.assertRaisesRegex(ValueError, "exactly"):
                user_program.audit(targets, {"proof_ok": wrong})

    def test_small_calls(self):
        rows = self.inspect("""type 'a tree = Leaf of 'a | Node of 'a tree * 'a tree
let ok = function Leaf _ -> true | Node _ -> false [@@vox.check]
let tag (x : 'a option list) = true [@@vox.check]""")
        pairs = list(data_example.calls("T", rows, limit=9))
        self.assertEqual(pairs[2][1], ("(T.Node ((T.Leaf false), (T.Leaf false)))",))
        self.assertIn(("((Some true) :: [])",), [xs for d, xs in pairs if d["name"] == "tag"])
        self.assertEqual(len(pairs), 18)
        self.assertIsNone(data_example.search("test.ml", "T", rows, lambda _: ["done"]))
        issue = data_example.search("test.ml", "T", rows, lambda _: ["2"])
        self.assertEqual((issue.code, issue.detail["native"]), ("V110", {"value": False}))
        with self.assertRaisesRegex(ValueError, "probe output"):
            data_example.search("test.ml", "T", rows, lambda _: ["-1"])

    def test_skip_uninhabited_inputs(self):
        rows = self.inspect("""type loop = Loop of loop
let ok (_ : loop) = true [@@vox.check]""")
        self.assertFalse(list(data_example.calls("T", rows)))
        self.assertIsNone(data_example.search("test.ml", "T", rows, lambda _: self.fail()))

    def test_boolean_and_names(self):
        for source in ["let ok x = Some x [@@vox.check]",
                       "type role = Goal_ok | Guest\nlet ok b = not b [@@vox.check]",
                       "let check_ok x = x\nlet ok _ = true [@@vox.check]"]:
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue):
                lower.render(self.file.name, self.inspect(source), 0, manual={"ok"})


if __name__ == "__main__":
    unittest.main()
