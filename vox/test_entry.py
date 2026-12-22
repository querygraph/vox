"""Close a public call over the actual validator and mapped function."""
import unittest

import derive
from diagnostics import Issue
from machine_goal import Goal
import module_api
from test_traversal import ArrayProgram

SAMPLE = """let valid (xs : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs

let advance (xs : int iarray) = Iarray.map succ xs
[@@vox.requires valid]

let try_advance (xs : int iarray) =
  if valid xs then Some (advance xs) else None
"""
TWO = """let ok (xs : int iarray) (_ : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs
let work (xs : int iarray) (_ : int iarray) = Iarray.map succ xs [@@vox.requires ok]
let step (a : int iarray) (b : int iarray) =
  if ok a b then Some (work a b) else None
"""


class Entry(ArrayProgram):
    def test_generated_route(self):
        module = self.program(SAMPLE)
        model = module.model()
        self.assertNotIn("parallel", model)
        self.assertIn("Code/Entry.antt", model["support"])
        self.assertIn("Code/Guard.antt", model["support"])
        route = module_api.conditions(model)["entryPoints"]["try_advance"]
        self.assertEqual(route["validator"]["uid"], module.functions["valid"][0]["uid"])
        self.assertEqual(route["worker"]["uid"], module.functions["advance"][0]["uid"])
        self.assertEqual(route["arguments"], [0])
        code = module.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertIn("Entry.Plan ℤ", code)
        self.assertIn("Entry.verify (try_advance", code)
        self.assertIn("(contract_advance lo₀ hi₀", code)
        self.assertEqual(code.count("Guard.prove "), 1)
        goal = Goal(module.functions["try_advance"][0], module.target)
        self.assertIn('"vox.Code.Entry.Verified"', goal.expected)
        self.assertIn('"vox.Code.try_advance"', goal.expected)
        self.assertIn("Entry.Verified", goal.manual()["goal"])

    def test_preserve_both_branch_and_argument_order(self):
        self.assertIn("Entry.verify (step", self.prove(TWO))
        for wrong in (TWO.replace("ok a b", "ok b a"), TWO.replace("work a b", "work b a"),
                      TWO.replace("work a b", "work a a"), TWO.replace("ok a b", "ok a a")):
            with self.subTest(src=wrong), self.assertRaisesRegex(Issue, "same unmodified"):
                self.program(wrong)

    def test_only_two_accepted_branches(self):
        for other in ("if valid xs then None else Some (advance xs)",
                      "if not (valid xs) then Some (advance xs) else None",
                      "if valid xs then Some xs else None", "Some (advance xs)",
                      "if valid xs then Some (advance xs) else Some xs",
                      "let copy = advance xs in if valid xs then Some copy else None"):
            src = SAMPLE.split("if valid xs")[0] + other
            with self.subTest(src=src), self.assertRaises(Issue):
                self.program(src)

    def test_caller_must_use_the_declared_guard(self):
        wrong = "let other (xs : int iarray) = Iarray.for_all (fun _ -> true) xs\n"
        for src in (wrong + SAMPLE.replace("if valid", "if other"),
                    SAMPLE.replace("[@@vox.requires valid]", ""),
                    SAMPLE + "[@@vox.requires valid]"):
            with self.subTest(src=src), self.assertRaises(Issue):
                self.program(src)

    def test_checked_worker_needed_before_reuse(self):
        self.witness(SAMPLE.replace("x < max_int", "x <= max_int"), "overflow")
        module = self.program(SAMPLE)
        with self.assertRaisesRegex(Issue, "entry calls"):
            module.prove(None, derive.Budget(4096), targets={"Code.entry_try_advance"})

    def test_worker_predicate_is_in_entry_goal(self):
        src = """let fits (xs : int iarray) i y =
  0 <= i && i < Iarray.length xs && Iarray.get xs i < y
""" + SAMPLE.replace("[@@vox.requires valid]", "[@@vox.requires valid]\n[@@vox.ensures_each fits]")
        code = self.prove(src)
        self.assertIn("fits lo₀ hi₀", code.split("pub entry_try_advance :")[1])
        self.witness(src.replace("Iarray.map succ", "Iarray.map (fun x -> x)"), "postcondition")

    def test_optional_readings(self):
        src = """let present (xs : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) xs

let copy (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires present]

let collect (xs : int option iarray) =
  if present xs then Some (copy xs) else None
"""
        self.assertIn("Entry.verify (collect", self.prove(src))
        self.witness(src.replace("Option.is_some", "Option.is_none"), "option_get")

    def test_no_calls_with_an_unchecked_effect(self):
        with self.assertRaises(Issue):
            self.program(SAMPLE.replace("if valid xs", "if (print_endline \"x\"; valid xs)"))


if __name__ == "__main__":
    unittest.main()
