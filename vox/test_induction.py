"""Structural proof search, with the exact same property for hand proofs."""
from copy import deepcopy
import unittest

from diagnostics import Issue
import lower
from test_programs import Capture
import user_program


COVER = """let rec cover = function
  | [] -> true
  | None :: rest -> cover rest
  | Some _ :: rest -> cover rest
let all xs = cover xs [@@vox.check]
"""

TREE = """type 'a tree = Leaf of 'a | Pair of 'a tree * 'a tree
let rec visit = function Leaf x -> x | Pair (a,b) -> visit a && visit b
let rec erase = function
  | Leaf _ -> Leaf true
  | Pair (a,b) -> Pair (erase a, erase b)
let ok xs = visit (erase xs) [@@vox.check]
"""


class Induction(Capture):
    def test_list(self):
        rows = self.inspect(COVER)
        code = lower.render(self.file.name, rows, 3).decode()
        self.assertIn("check_all [] = refl", code)
        self.assertIn("(none ∷ v₀x₁) = Prim.simp", code)
        self.assertIn("((some v₀x₀x₀) ∷ v₀x₁) = Prim.simp", code)
        self.assertEqual(code.count("(check_all {A₀ = A₀} v₀x₁)"), 2)
        with self.assertRaisesRegex(Issue, "all needs 3 cases"):
            lower.render(self.file.name, rows, 2)
        written = lower.render(self.file.name, rows, 0, manual={"all"}).decode()
        self.assertNotIn("check_all", written)
        self.assertIn(lower.goal(rows[-1])["goal"], written)

    def test_draft(self):
        rows = self.inspect(TREE)
        text = lower.split_goal(self.file.name, rows, "ok", 4)
        self.assertIn("from Code use Leaf, Pair", text)
        self.assertIn("proof_ok : Code.Goal_ok", text)
        self.assertIn("= ?  -- Try Prim.simp", text)
        self.assertEqual(text.count("(proof_ok "), 2)
        data = self.inspect(COVER)
        with self.assertRaisesRegex(Issue, "all needs 3 cases"):
            lower.split_goal(self.file.name, data, "all", 2)
        proof = lower.split_goal(self.file.name, data, "all", 3)
        self.assertIn("from std.List use [], ◌∷◌", proof)
        self.assertIn("proof_all A₀ [] = ?  -- Try refl", proof)

    def test_two_children(self):
        code = self.model(TREE)
        step, = (s for s in code.splitlines() if " = Prim.simp " in s)
        self.assertIn("(Pair v₀x₀ v₀x₁)", step)
        self.assertTrue(step.endswith("((check_ok {A₀ = A₀} v₀x₀), (check_ok {A₀ = A₀} v₀x₁))"))

    def test_polymorphic_argument(self):
        rows = self.inspect("""let rec retain tag = function
 | [] -> true
 | _ :: xs -> retain tag xs
let call a b (ys : 'c list) = retain (a,b) ys [@@vox.check]""")
        text = lower.render(self.file.name, rows).decode()
        self.assertIn("retain {A₀ = (A₀ × A₁)} {A₁ = A₂} (x₀, x₁) x₂", text)
        bad = deepcopy(rows)
        bad[-1]["body"]["type"] = ["data", "option", ["param", 0]]
        bad[-1]["output"] = bad[-1]["body"]["type"]
        with self.assertRaisesRegex(Issue, "call does not match"):
            lower.render(self.file.name, bad)

    def test_recursive_argument(self):
        text = self.model("""let rec keep a b =
  match b with [] -> true | _ :: tail -> keep a tail
let check (first : 'a list) (second : 'b list) = keep first second [@@vox.check]""")
        steps = [s for s in text.splitlines() if " = Prim.simp " in s]
        self.assertEqual(len(steps), 2)
        self.assertTrue(all(s.endswith(" v₁x₁)") for s in steps))
        self.assertTrue(any("(v₀x₀ ∷ v₀x₁) v₁x₁)" in s for s in steps))

    def test_aliased_input(self):
        text = self.model(COVER.split("let all")[0] + """
let forward xs = let first = xs in let alias = first in cover alias
let checked a = forward a [@@vox.check]
""")
        self.assertEqual(text.count(" = Prim.simp "), 2)
        self.assertIn("(check_checked {A₀ = A₀} v₀x₁)", text)

    def test_unrelated_recursion(self):
        text = self.model(COVER.split("let all")[0] + "let ok (xs : bool list) = true [@@vox.check]")
        self.assertNotIn("Prim.simp", text)
        self.assertEqual(text.count(" = refl"), 2)

    def test_case_diagnostic(self):
        rows = self.inspect(TREE)
        text = lower.render(self.file.name, rows).decode()
        line = next(s for s in text.splitlines() if "Prim.simp" in s)

        def report(reason):
            return list(user_program.case_issues(self.file.name, line, reason, [rows[-1]], standalone=True))
        self.assertEqual(report("note: already reflexive"), [])
        failure, = report("NoProofFound")
        self.assertEqual(failure.code, "V302")
        self.assertEqual(failure.detail["goal"], "ok (Pair v₀x₀ v₀x₁)")
        self.assertIn("--goal ok", failure.message)

    def test_budget_before_nested_product(self):
        fields = "bool * " * 70 + "chain"
        pats = "_, " * 70 + "tail"
        rows = self.inspect(f"""type chain = End | Next of {fields}
let rec seen = function End -> true | Next ({pats}) -> seen tail
[@@vox.check]""")
        with self.assertRaisesRegex(Issue, str(1 + 2**70)) as failure:
            lower.render(self.file.name, rows)
        self.assertEqual(failure.exception.code, "V402")
        self.assertIn(b"Goal_seen", lower.render(self.file.name, rows, 0, manual={"seen"}))


if __name__ == "__main__":
    unittest.main()
