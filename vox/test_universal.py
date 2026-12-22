"""Use a successful for_all as a fact at the worker's own position."""
import unittest

import derive
from diagnostics import Issue
from machine_example import Evaluator
from machine_goal import Goal
from test_search import array
from test_traversal import ArrayProgram

SAMPLE = """let valid (xs : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs

let advance (xs : int iarray) = Iarray.map succ xs
[@@vox.requires valid]
"""


class Universal(ArrayProgram):
    def test_full_validator_in_the_checked_conclusion(self):
        mod = self.program(SAMPLE)
        model = mod.model()
        self.assertIn("Code/Guard.antt", model["support"])
        self.assertIn("Code/Decision.antt", model["support"])
        self.assertNotIn("Code/Parallel.antt", model["support"])
        self.assertTrue(model["contracts"]["advance"]["requires"]["universal"])
        code = mod.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertIn("Guard.prove (valid ", code)
        self.assertIn("Guard.at", code)
        goal = Goal(mod.functions["advance"][0], mod.target)
        self.assertIn('"vox.Code.Guard.given" ("vox.Code.valid"', goal.expected)
        manual = goal.manual()
        self.assertIn("Guard.Cases (valid", manual["goal"])
        self.assertIn("Guard.given (valid", manual["goal"])
        self.assertIn("λ i live. ?", manual["template"])

    def test_precondition_prevents_a_real_overflow(self):
        for src in (SAMPLE.replace("x < max_int", "x <= max_int"), SAMPLE.split("[@@")[0]):
            d = self.witness(src, "overflow")
            self.assertEqual(d["fault"]["position"], 0)
            self.assertEqual(d["inputs"][0]["cells"][0]["value"], 2 ** 30 - 1)

    def test_all_positions_before_any_worker(self):
        mod = self.program(SAMPLE)
        fn = mod.functions["advance"][0]
        for at in [0, 1, 2]:
            run = Evaluator(mod)
            self.assertEqual(run.replay(fn, [array(0, 1, mod.target["maximum"])], at),
                             dict(outside=True))
            self.assertEqual(run.errors, [])
        run = Evaluator(mod)
        self.assertEqual(run.replay(fn, [array(-2, 0, 1)], 2), dict(value=2))

    def test_precondition_is_not_implicitly_true(self):
        src = """let good (xs : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) xs

let values (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires good]

let empty (xs : int iarray) = Iarray.for_all (fun _ -> false) xs

let never (xs : int iarray) = Iarray.map (fun x -> x + max_int) xs
[@@vox.requires empty]
"""
        self.assertIn("Guard.prove (empty", self.prove(src))
        self.witness(src.replace("(fun _ -> false)", "(fun _ -> true)"), "overflow")
        self.witness(src.replace("Option.is_some x", "Option.is_none x"), "option_get")

    def test_same_parameter_position(self):
        good = """let safe (_ : int iarray) (xs : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs
let next (_ : int iarray) (ys : int iarray) =
  Iarray.map (fun n -> n + 1) ys [@@vox.requires safe]"""
        self.assertIn("Guard.prove (safe", self.prove(good))
        with self.assertRaisesRegex(Issue, "same input array"):
            self.program(good.replace("let next (_", "let next (other").replace("1) ys", "1) other"))

    def test_existence_does_not_imply_everywhere(self):
        with self.assertRaisesRegex(Issue, "Iarray.for_all"):
            self.program(SAMPLE.replace("for_all", "exists"))

    def test_criterion_type_and_placement(self):
        head = SAMPLE.split("let advance")[0]
        for src in (head + "let f (xs : int iarray) = 42 [@@vox.requires valid]",
                    head + "let f (xs : int iarray) = Iarray.fold_left max 0 xs [@@vox.requires valid]",
                    head + "let f (xs : int iarray) = Iarray.exists (fun _ -> true) xs [@@vox.requires valid]",
                    head + "let f (xs : bool iarray) = Iarray.map (fun x -> x) xs [@@vox.requires valid]",
                    head + "let f (xs : int iarray) = 0 [@@vox.ensures valid]"):
            with self.subTest(src=src), self.assertRaises(Issue):
                self.program(src)

    def test_bound_captured_by_the_validator(self):
        src = """let within cap (a : int iarray) = Iarray.for_all (fun x -> x < cap) a
let f (_ : int) (xs : int iarray) = Iarray.map succ xs [@@vox.requires within]"""
        self.assertIn("Guard.prove", self.prove(src))
        self.witness(src.replace("x < cap", "x <= cap"), "overflow")


if __name__ == "__main__":
    unittest.main()
