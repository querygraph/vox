"""Polymorphic promises must specialize in one direction and at every use."""
import unittest

from diagnostics import Issue
from machine_goal import Goal
from machine_types import BOOL, INT
from test_traversal import ArrayProgram

SAMPLE = """let inside xs i = 0 <= i && i < Iarray.length xs

let reading (xs : int iarray) i =
  max 0 (Iarray.get xs i)
[@@vox.requires inside]

let enabled (xs : bool iarray) i =
  Iarray.get xs i
[@@vox.requires inside]

let some (x : int option) = Option.is_some x
let none (x : int option) = Option.is_none x

let correct levels flags i value =
  if inside levels i && inside flags i && Iarray.get flags i then
    some value && Option.get value = max 0 (Iarray.get levels i)
  else none value

let sample levels flags i =
  if inside levels i && inside flags i && enabled flags i then
    Some (reading levels i)
  else None
[@@vox.ensures correct]"""
STEPS = """let positive width _ = width > 0
let right width xs i v =
  width > 0 && 0 <= i && i < Iarray.length xs && v = i / width
let rows w (xs : int iarray) =
  Iarray.mapi (fun i _ -> i / w) xs
[@@vox.requires positive]
[@@vox.ensures_each right]

let progress xs k n = 0 <= n && n <= k && k <= Iarray.length xs
let unit_change _ _ (x : int) y =
  x < max_int && x >= 0 && x <= y && y <= x + 1
let count (xs : bool iarray) =
  Iarray.fold_left (fun n x -> if x then n + 1 else n) 0 xs
[@@vox.invariant progress]
[@@vox.step unit_change]"""


class Instances(ArrayProgram):
    def test_separate_applications_of_one_guard(self):
        module = self.program(SAMPLE)
        first = module.contracts["reading"]["requires"]
        second = module.contracts["enabled"]["requires"]
        self.assertEqual(first["uid"], second["uid"])
        self.assertEqual(first["types"], [INT])
        self.assertEqual(second["types"], [BOOL])
        self.assertNotIn("types", module.contracts["sample"]["ensures"])
        proof = self.prove(SAMPLE)
        self.assertIn("Contract.require (inside {A₀ = ℤ}", proof)
        self.assertIn("Contract.require (inside {A₀ = Bool}", proof)
        self.assertIn("reading requires inside [int]", proof)
        self.assertIn("enabled requires inside [bool]", proof)
        self.assertIn("none as none₀", proof)
        self.assertIn("(some₀ ", proof)
        self.assertIn("(some lo₀ hi₀", proof)

    def test_type_of_checked_conclusion(self):
        module = self.program(SAMPLE)
        goals = {key: Goal(module.functions[name][0], module.target).expected
                 for key, name in module.automatic.items()}
        module.audit(module.automatic, goals)
        key = "Code.contract_reading"
        name = '"vox.Code.inside" '
        self.assertIn(name + '"std.Int.ℤ"', goals[key])
        wrong = goals[key].replace(name + '"std.Int.ℤ"', name + '"std.Bool.Bool"')
        with self.assertRaisesRegex(ValueError, "predicate"):
            module.audit(module.automatic, dict(goals, **{key: wrong}))

    def test_specialization_runs_only_from_predicate_to_use(self):
        broad = """let within xs n = 0 <= n && n <= Iarray.length xs
let n (xs : int iarray) = Iarray.length xs [@@vox.ensures within]"""
        self.assertIn("within {A₀ = ℤ}", self.prove(broad))
        narrow = broad.replace("within xs", "within (xs : int iarray)").replace(
            "let n (xs : int iarray)", "let n xs")
        with self.assertRaises(Issue) as failure:
            self.program(narrow)
        self.assertEqual(failure.exception.code, "V301")
        self.assertIn("int iarray -> int -> bool", failure.exception.message)
        self.assertIn("'a iarray -> int -> bool", failure.exception.message)

    def test_repeated_parameter_is_one_type(self):
        src = """let fit (xs : 'a iarray) (ys : 'a iarray) =
  Iarray.length xs <= Iarray.length ys
let f (xs : int iarray) (_ : int iarray) = Iarray.length xs
[@@vox.requires fit]"""
        self.assertIn("fit {A₀ = ℤ}", self.prove(src))
        with self.assertRaisesRegex(Issue, "int iarray -> bool iarray"):
            self.program(src.replace("(_ : int", "(_ : bool"))

    def test_types_from_nested_arguments_and_result(self):
        src = """let valid xs _ = Iarray.length xs >= 0
let n (xs : int option iarray) = Iarray.length xs [@@vox.ensures valid]"""
        self.assertIn("valid {A₀ = (Option ℤ)} {A₁ = ℤ}", self.prove(src))
        rule = self.program(src).contracts["n"]["ensures"]
        self.assertEqual(rule["types"], [["data", "option", INT], INT])

    def test_reached_guard_at_the_flag_read(self):
        src = SAMPLE.replace("inside flags i && enabled", "inside levels i && enabled")
        error = self.witness(src, "precondition")
        self.assertEqual(error["fault"]["function"], "enabled")
        self.assertEqual(error["inputs"][1]["length"], 0)

    def test_fold_invariant_step_and_pointwise_result(self):
        module = self.program(STEPS)
        goal = module.goal("count")
        self.assertIn("run₀_progress {A₀ = Bool}", goal["goal"])
        step = module.contracts["count"]["step"]
        self.assertEqual(step["types"], [["data", "iarray", BOOL], INT])
        self.assertIn("run₀_positive {A₀ = (Machine.Buffer ℤ)}", module.goal("rows")["goal"])
        proof = self.prove(STEPS)
        self.assertIn("Iteration.check ", proof)
        self.assertIn("right {A₀ = ℤ}", proof)

    def test_independent_arity_and_private_uses(self):
        src = """let valid _ i _ = i >= 0
let f (xs : 'a iarray) i (_ : int) = Iarray.length xs [@@vox.requires valid]
let checked (xs : bool iarray) = f xs 0 1"""
        # A marker does not constrain an unused OxCaml argument.
        with self.assertRaisesRegex(Issue, "This use needs"):
            self.program(src)
        text = self.prove(src.replace(") i (_", ") (i : int) (_"))
        self.assertIn("valid {A₀ = (Machine.Buffer A₀)} {A₁ = ℤ}", text)
        self.assertIn("Contract.require (valid {A₀ = (Machine.Buffer Bool)} {A₁ = ℤ}", text)


if __name__ == "__main__":
    unittest.main()
