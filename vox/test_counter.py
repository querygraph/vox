"""The actual cell, old value and event must agree at every visit."""
import unittest

from diagnostics import Issue
from machine_goal import Goal
import module_api
from test_fold import COUNT as FOLD
from test_traversal import ArrayProgram

LOOP = """let counted (_ : int iarray) (seen : int) total = 0 <= total && total <= seen

let within (xs : int iarray) n = 0 <= n && n <= Iarray.length xs

let count (xs : int iarray) =
  let n = ref 0 in
  for i = 0 to Iarray.length xs - 1 do
    if Iarray.get xs i >= 0 then incr n
  done;
  !n
[@@vox.invariant counted]
[@@vox.ensures within]"""

RULE = """let changed (xs : int iarray) i (old : int) result =
  0 <= i && i < Iarray.length xs && 0 <= old && old < max_int &&
  result = (if Iarray.get xs i >= 0 then old + 1 else old)
"""
STEP = "[@@vox.step changed]"
ACTION = "if Iarray.get xs i >= 0 then incr n"


def checked(source):
    return RULE + source + "\n" + STEP


class Counter(ArrayProgram):
    def test_public_and_private_claims(self):
        module = self.program(LOOP)
        conditions = module_api.conditions(module.model())
        self.assertNotIn("parallel", conditions)
        call = conditions["folds"]["calls"]["count"]
        self.assertEqual(call["operation"], "for")
        cell = call["cell"]
        self.assertEqual(set(cell), {"create", "loop", "writes", "return"})
        self.assertEqual(len(cell["writes"]), 1)
        fn, body = module.functions["count"]
        self.assertNotEqual(body.source["index"]["slot"], body.source["accumulator"]["slot"])
        goal = Goal(fn, module.target)
        self.assertIn('"vox.Code.Iteration.Verified"', goal.expected)
        self.assertNotIn("WithSteps", goal.expected)
        self.assertIn("Iteration.verify ", self.prove(LOOP))

    def test_same_public_rule_on_fold_and_loop(self):
        for src in (FOLD, LOOP):
            with self.subTest(source=src):
                code = checked(src)
                module = self.program(code)
                fn = module.functions["count"][0]
                goal = Goal(fn, module.target)
                self.assertIn('"vox.Code.Iteration.WithSteps"', goal.expected)
                self.assertIn('vox.Code.changed', goal.expected)
                self.assertIn("uid", fn["step"])
                self.assertEqual(goal.manual()["template"].count("?"), 3)
                self.assertIn("Iteration.check ", self.prove(code))

    def test_skipping_an_event_respects_the_bound(self):
        for source in (LOOP.replace("incr n", "()"), FOLD.replace("n + 1", "n")):
            with self.subTest(source=source):
                self.prove(source)
                issue = self.witness(checked(source), "transition")
                fault = issue["fault"]
                self.assertEqual((fault["predicate"], fault["step"]), ("changed", 0))
                self.assertEqual((fault["before"], fault["after"]), (0, 0))
                self.assertEqual(issue["inputs"][0]["length"], 1)

    def test_jump_permitted_by_the_count_at_the_second_step(self):
        # Fits 0 <= n <= i + 1, but jumps twice on one event.
        action = "if i = 1 && !n = 0 then n := 2 else " + ACTION
        code = LOOP.replace(ACTION, action)
        self.prove(code)
        issue = self.witness(checked(code), "transition")
        fault = issue["fault"]
        self.assertEqual((fault["step"], fault["before"], fault["after"]), (1, 0, 2))
        self.assertEqual(issue["observed"]["value"], 2)

    def test_bindings_conditions_and_assertions(self):
        action = """let i = Iarray.get xs i in
    let old = !n in
    assert (old >= 0);
    if i < 0 then () else n := old + 1"""
        src = checked(LOOP.replace(ACTION, action))
        self.assertIn("Iteration.check ", self.prove(src))
        issue = self.witness(src.replace("old >= 0", "old > 0"), "assertion")
        self.assertEqual(issue["fault"]["step"], 0)

    def test_step_alone(self):
        code = """let retained (_ : bool iarray) (_ : int) (x : int) (y : int) = x = y
let f (xs : bool iarray) =
  let n = ref min_int in
  for i = 0 to Iarray.length xs - 1 do n := !n done;
  !n
[@@vox.step retained]"""
        self.assertIn("Iteration.check ", self.prove(code))
        self.assertEqual(self.witness(code.replace("n := !n", "decr n"), "overflow")[
            "fault"]["step"], 0)

    def test_no_divergence_between_the_guard_and_the_rule(self):
        src = "let nonempty (xs : int iarray) = Iarray.length xs > 0\n" + checked(LOOP)
        src += "\n[@@vox.requires nonempty]"
        m = self.program(src)
        goal = Goal(m.functions["count"][0], m.target)
        self.assertIn("Checked.under", goal.manual()["goal"])
        proof = self.prove(src)
        self.assertIn("Iteration.check ", proof)
        self.assertIn("Contract.given ", proof)

    def test_loop_bounds_and_binding_identity(self):
        for old, new in (
                ("- 1 do", "- 2 do"), ("0 to", "1 to"),
                ("0 to Iarray.length xs - 1", "Iarray.length xs - 1 downto 0"),
                ("for i", "let alias = n in for i"), ("incr n", "let r = n in incr r"),
                ("incr n", "let n = ref !n in incr n"), ("!n", "!n + 1"),
                ("incr n", "(incr n; incr n)"), ("incr n", "n := (incr n; !n)"),
                ("Iarray.get xs i", "(incr n; !n)"),
                ("for i", "let incr _ = () in for i")):
            with self.subTest(new=new), self.assertRaises(Issue) as caught:
                self.program(LOOP.replace(old, new))
            self.assertEqual(caught.exception.code, "V201")

    def test_implicit_arithmetic_and_bounds(self):
        for action, kind in (("if Iarray.get xs (i+1) > 0 then incr n", "bounds"),
                             ("decr n", "invariant"), ("n := !n + 2", "invariant")):
            with self.subTest(action=action):
                issue = self.witness(LOOP.replace(ACTION, action), kind)
                if kind == "invariant":
                    self.assertEqual(issue["fault"]["visited"], 1)
                else:
                    self.assertEqual(issue["fault"]["step"], 0)
        code = """let f (xs : int iarray) =
  let n = ref max_int in
  for i = 0 to Iarray.length xs - 1 do Stdlib.incr n done;
  !n"""
        issue = self.witness(code, "overflow")
        self.assertEqual(issue["fault"]["wrapped"], -(2**30))
        wrap = code.replace("Stdlib.incr n", "n := ((!n + 1) [@vox.wrap])")
        self.assertIn("Iteration.verify ", self.prove(wrap))

    def test_public_rule_in_interface(self):
        body = self.inspect(checked(LOOP))
        signature = """val changed : int iarray -> int -> int -> int -> bool
val within : int iarray -> int -> bool
val count : int iarray -> int [@@vox.ensures within] """ + STEP

        def api(text):
            sig = dict(declarations=self.inspect(text, interface=True))
            return module_api.declarations(self.file.name, dict(declarations=body, signature=sig))

        ds = api(signature)
        self.assertFalse(ds[1]["public"])
        self.assertEqual(ds[-1]["step"]["name"], "changed")
        with self.assertRaisesRegex(Issue, "Export the predicate"):
            api(signature.split("\n", 1)[1])
        for replacement in ("", "[@@vox.step different]"):
            with self.assertRaisesRegex(Issue, "declare the same"):
                api(signature.replace(STEP, replacement))

    def test_wrong_rule(self):
        with self.assertRaisesRegex(Issue, "duplicate"):
            self.program(checked(LOOP) + " " + STEP)
        for src in (LOOP + " [@@vox.step counted]",
                    RULE + "let f (xs : int iarray) = Iarray.length xs " + STEP):
            with self.subTest(src=src), self.assertRaises(Issue) as caught:
                self.program(src)
            self.assertEqual(caught.exception.code, "V301")


if __name__ == "__main__":
    unittest.main()
