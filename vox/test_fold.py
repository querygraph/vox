"""Immutable folds must execute the seed and every step, in order."""
import unittest

from diagnostics import Issue
import machine
from machine_goal import Goal
import module_api
from test_traversal import ArrayProgram

COUNT = """let counted (_ : int iarray) (seen : int) total = 0 <= total && total <= seen

let within (xs : int iarray) n = 0 <= n && n <= Iarray.length xs

let count xs =
  Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs
[@@vox.invariant counted]
[@@vox.ensures within]"""
LAST = """let current (initial : int) xs n value =
  if n <= 0 then value = initial
  else n <= Iarray.length xs && value = Iarray.get xs (n - 1)
let end_value initial xs value = current initial xs (Iarray.length xs) value
let last (initial : int) (xs : int iarray) = Iarray.fold_left (fun _ x -> x) initial xs
[@@vox.invariant current]
[@@vox.ensures end_value]"""
SUM = "let sum xs = Iarray.fold_left ( + ) 0 xs"


class Folds(ArrayProgram):
    def test_count(self):
        module = self.program(COUNT)
        conditions = module_api.conditions(module.model())
        self.assertNotIn("parallel", conditions)
        calls = conditions["folds"]["calls"]
        self.assertEqual(calls["count"]["lengthParameter"], 0)
        self.assertEqual(calls["count"]["operation"], "Iarray.fold_left")
        fn, e = module.functions["count"]
        self.assertNotEqual(e.source["index"]["slot"], e.source["accumulator"]["slot"])
        self.assertIn("uid", fn["invariant"])
        self.assertEqual(fn["invariant"]["name"], "counted")
        goal = Goal(fn, module.target)
        self.assertTrue(goal.expected.startswith('"vox.Code.Fold.Verified" lo₀ hi₀ ("vox.Code.count"'))
        self.assertIn('"vox.Code.run₀_counted"', goal.expected)
        self.assertIn('"vox.Code.within"', goal.expected)
        self.assertEqual(goal.manual()["template"].count("?"), 3)
        body = self.prove(COUNT)
        self.assertIn("Fold.verify ", body)
        self.assertNotIn("Parallel.", body)

    def test_last_depends_on_order_and_the_empty_case(self):
        self.assertIn("Fold.verify ", self.prove(LAST))
        error = self.witness(LAST.replace("fun _ x -> x", "fun a _ -> a"), "invariant")
        self.assertEqual(error["fault"]["visited"], 1)
        error = self.witness(LAST.replace("value = initial", "value <> initial"), "invariant")
        self.assertEqual(error["inputs"][1]["length"], 0)

    def test_wrong_result_is_not_an_arbitrary_accumulator(self):
        for weak in (COUNT.replace(" && total <= seen", ""),
                     COUNT.replace("[@@vox.invariant counted]", "")):
            with self.subTest(weak=weak), self.assertRaises(Issue) as caught:
                self.prove(weak)
            self.assertEqual(caught.exception.code, "V302")
            self.assertIn("induction step", caught.exception.message)
            self.assertNotIn("inputs", caught.exception.detail)

    def test_invariant_needed_on_return(self):
        wrong = COUNT.replace("n <= Iarray.length xs", "n < Iarray.length xs")
        issue = self.witness(wrong, "postcondition")
        self.assertEqual(issue["inputs"][0]["length"], 0)
        # A true promise about the original count, unavailable from
        # the chosen invariant alone.
        weak = COUNT.replace("0 <= total && ", "")
        with self.assertRaisesRegex(Issue, "return value"):
            self.prove(weak)

    def test_issued_at_the_actual_step(self):
        for code in (SUM, SUM.replace("( + )", "(fun a b -> a + b)")):
            result = self.witness(code, "overflow")
            self.assertEqual(result["fault"]["step"], 1)
            self.assertEqual(result["inputs"][0]["length"], 2)
            self.assertEqual(result["observed"]["value"], result["fault"]["wrapped"])

    def test_seed_and_discarded_results(self):
        issue = self.witness("let f n xs = Iarray.fold_left max (n + 1) xs", "overflow")
        self.assertEqual(issue["inputs"], [2**30 - 1, dict(length=0, cells=[], default=0)])
        self.assertNotIn("step", issue["fault"])
        issue = self.witness("let f xs = Iarray.fold_left (fun n x -> let _ = n + x in x) 0 xs",
                             "overflow")
        self.assertNotEqual(issue["fault"]["wrapped"], issue["observed"]["value"])

    def test_named_function_and_assumption(self):
        source = """let present (x : int option) = Option.is_some x
let unwrap (x : int option) = Option.get x [@@vox.requires present]
let step (n : int) (x : int option) = if Option.is_none x then n else max n (unwrap x)
let peak xs = Stdlib.Iarray.fold_left step min_int xs"""
        self.assertIn("Fold.verify ", self.prove(source))
        # A wrong top-level step fails in its own right. Put
        # the error inside the loop to check this call path too.
        bad = source.replace("fold_left step", "fold_left (fun n x -> max n (unwrap x))")
        self.assertEqual(self.witness(bad, "precondition")["fault"]["step"], 0)

    def test_bounds_on_a_different_input(self):
        code = """let f (other : int iarray) (xs : int iarray) =
  Iarray.fold_left (fun _ _ -> Iarray.get other 0) 0 xs"""
        issue = self.witness(code, "bounds")
        self.assertEqual([a["length"] for a in issue["inputs"]], [0, 1])

    def test_guard_controls_every_obligation(self):
        code = """let room n (_ : int iarray) = n < max_int
let guard n (xs : int iarray) = Iarray.fold_left max (n + 1) xs
[@@vox.requires room]"""
        self.assertIn("Contract.given ", self.prove(code))
        self.assertEqual(self.witness(code.replace("n < max_int", "n <= max_int"),
                                      "overflow")["inputs"][0], 2**30 - 1)
        module = self.program(code)
        goal = Goal(module.functions["guard"][0], module.target).manual()
        self.assertIn("Checked.under", goal["goal"])
        self.assertEqual(goal["template"].count("?"), 1)

    def test_contract_errors(self):
        for source in (COUNT.replace("invariant counted", "invariant within"),
                       COUNT.replace("invariant counted", "invariant absent"),
                       COUNT.replace("Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs",
                                     "Iarray.length (xs : int iarray)"),
                       COUNT.replace("invariant counted", "ensures_each counted")):
            with self.subTest(source=source), self.assertRaises(Issue) as caught:
                self.program(source)
            self.assertEqual(caught.exception.code, "V301")

    def test_reject_unmodeled_shapes(self):
        for source in (SUM.replace("0 xs", "0 xs + 1"),
                       SUM + "\nlet inc xs = sum xs + 1",
                       "let f xs = Iarray.fold_left (fun b x -> b && x) true xs",
                       "let f xs = Iarray.fold_left ( + ) 0 (Iarray.map abs xs)"):
            with self.subTest(source=source), self.assertRaises(Issue) as caught:
                self.program(source)
            self.assertEqual(caught.exception.code, "V201")

    def test_invariant_can_stay_private(self):
        body = self.inspect(COUNT)
        interface = """val within : int iarray -> int -> bool
val count : int iarray -> int [@@vox.ensures within]"""

        def api(text):
            sig = dict(declarations=self.inspect(text, interface=True))
            return module_api.declarations(self.file.name, dict(declarations=body, signature=sig))

        ds = api(interface)
        self.assertFalse(ds[0]["public"])
        self.assertEqual(ds[-1]["invariant"]["file"], self.file.name)
        with self.assertRaisesRegex(Issue, "declare the same"):
            api(interface.split(" [@@vox.ensures")[0])
        with self.assertRaisesRegex(Issue, "Export the predicate"):
            api(interface + " [@@vox.invariant counted]")
        with self.assertRaisesRegex(Issue, "declare the same"):
            api(interface + " [@@vox.invariant different]")

    def test_budget_is_enforced(self):
        import derive
        program = self.program(COUNT)
        with self.assertRaises(Issue) as failure:
            program.prove(None, derive.Budget(1))
        self.assertEqual(failure.exception.code, "V402")

    def test_real_faults_on_short_inputs_only(self):
        code = """let big (a : int iarray) = Iarray.length a >= 3
let sum xs = Iarray.fold_left ( + ) 0 xs [@@vox.requires big]"""
        with self.assertRaises(Issue) as failure:
            self.prove(code)
        # A bound on diagnostics can never be a proof or evidence of safety.
        self.assertEqual(failure.exception.code, "V302")
        self.assertNotIn("inputs", failure.exception.detail)

    def test_capture_does_not_share_slots(self):
        ds = self.inspect(SUM)
        e = ds[0]["body"]
        e["index"]["slot"] = e["accumulator"]["slot"]
        with self.assertRaisesRegex(Issue, "duplicate local slot"):
            machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), ds)


if __name__ == "__main__":
    unittest.main()
