"""The original item belongs to the first hit, including an empty option."""
import unittest

import derive
from diagnostics import Issue
from machine_example import Evaluator
from machine_goal import Goal
import module_api
from test_search import array
from test_traversal import ArrayProgram

PROGRAM = """let above limit (xs : int iarray) i =
  i >= 0 && i < Iarray.length xs && Iarray.get xs i > limit

let first_above (limit : int) (xs : int iarray) =
  Iarray.find_index (fun x -> limit < x) xs
[@@vox.first above]

let value (limit : int) (xs : int iarray) =
  Iarray.find_opt (fun x -> x > limit) xs
[@@vox.first above]

let first_false (xs : bool iarray) =
  Iarray.find_opt (fun ok -> not ok) xs

let missing (xs : int option iarray) i =
  i >= 0 && i < Iarray.length xs &&
  (match Iarray.get xs i with Some _ -> false | None -> true)

let first_missing (xs : int option iarray) =
  Iarray.find_opt (fun x -> match x with None -> true | Some _ -> false) xs
[@@vox.first missing]"""
NONE = {"tag": "None"}


def some(value):
    return dict(tag="Some", value=value)


class Found(ArrayProgram):
    def test_share_an_index_and_a_value_predicate(self):
        mod = self.program(PROGRAM)
        model = mod.model()
        searches = module_api.conditions(model)["searches"]
        self.assertNotIn("parallel", model)
        self.assertIn("Code/Found.antt", model["support"])
        self.assertIn("Code/Search.antt", model["support"])
        index, value = (searches["calls"][k] for k in ("first_above", "value"))
        self.assertEqual(index["operation"], "Iarray.find_index")
        self.assertEqual(value["operation"], "Iarray.find_opt")
        self.assertNotEqual(index["declaration"], value["declaration"])
        self.assertEqual(value["lengthParameter"], 1)
        self.assertIn("Iarray.find_opt tests", " ".join(searches["assumptions"]))
        self.assertIn("Iarray.find_index tests", " ".join(searches["assumptions"]))
        self.assertEqual(model["contracts"]["first_above"]["first"]["uid"],
                         model["contracts"]["value"]["first"]["uid"])
        code = mod.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertIn("Found.verify (value", code)
        self.assertIn("Search.verify (first_above", code)
        self.assertIn("Found.correct (first_false", code)
        spec = Goal(mod.functions["first_missing"][0], mod.target)
        self.assertIn('"vox.Code.Found.Verified" ("std.Option.Option"', spec.expected)
        self.assertIn('"vox.Code.run₀_missing"', spec.expected)
        self.assertIn("Found.Checks", spec.manual()["goal"])
        self.assertEqual(spec.manual()["template"].count("?"), 1)

    def test_read_the_correct_index(self):
        mod = self.program(PROGRAM)
        for xs, i in [((), None), ((2,), None), ((4, 4, 3), 0), ((2, 5, 9), 1), ((0, 1, 8), 2)]:
            for op, expected in (("first_above", i), ("value", None if i is None else xs[i])):
                run = Evaluator(mod)
                answer = run.replay(mod.functions[op][0], [2, array(*xs)])
                self.assertEqual(answer, dict(value=NONE if i is None else some(expected)))
                self.assertEqual(run.errors, [])

    def test_present_missing_and_absent_are_different(self):
        mod = self.program(PROGRAM)
        for xs, expected in [((), NONE), ((some(4),), NONE), ((some(0), NONE, some(9)), some(NONE))]:
            run = Evaluator(mod)
            self.assertEqual(run.replay(mod.functions["first_missing"][0], [array(*xs)]),
                             dict(value=expected))
            self.assertFalse(run.errors)
        d = self.witness(PROGRAM.replace("None -> true | Some _ -> false",
                                         "None -> false | Some _ -> false"), "first")
        self.assertEqual(d["observed"]["value"], NONE)
        self.assertEqual(d["fault"]["expected"], some(NONE))

    def test_wrong_item_even_when_both_answers_are_present(self):
        d = self.witness("""let need_pair (xs : int iarray) =
  Iarray.length xs >= 2 && Iarray.get xs 0 = 2 && Iarray.get xs 1 = 3
let above (xs : int iarray) i =
  0 <= i && i < Iarray.length xs && Iarray.get xs i > 2
let first (xs : int iarray) =
  Iarray.find_opt (fun x -> x >= 2) xs
[@@vox.requires need_pair]
[@@vox.first above]
""", "first")
        self.assertEqual(d["fault"]["searchIndex"], 0)
        self.assertEqual(d["observed"]["value"], some(2))
        self.assertEqual(d["fault"]["expected"], some(3))

    def test_changing_the_position_can_preserve_the_value(self):
        with self.assertRaises(Issue) as failure:
            self.prove("""let pair (xs : int iarray) =
  Iarray.length xs >= 2 && Iarray.get xs 0 = Iarray.get xs 1
let second (_ : int iarray) i = i = 1
let first (xs : int iarray) =
  Iarray.find_opt (fun _ -> true) xs
[@@vox.requires pair]
[@@vox.first second]
""")
        self.assertEqual(failure.exception.code, "V302")

    def test_criterion_refers_to_another_input(self):
        self.witness("""let ok (a : int iarray) (_ : int iarray) i =
  0 <= i && i < Iarray.length a && Iarray.get a i < 0
let f (_ : int iarray) (b : int iarray) =
  Iarray.find_opt (fun x -> x < 0) b
[@@vox.first ok]""", "first")

    def test_known_function_and_array(self):
        for code in ("let f p (a : int iarray) = Iarray.find_opt p a",
                     "let f (a : int iarray) = Iarray.find_opt (fun x -> x = 0) (Iarray.map Fun.id a)",
                     "let f (a : int iarray) = Iarray.find_opt (fun x -> print_int x; true) a",
                     "module Iarray = struct let find_opt _ _ = None end\n"
                     "let f (a : int iarray) : int option = Iarray.find_opt (fun _ -> true) a"):
            with self.subTest(code=code), self.assertRaises(Issue):
                self.program(code)

    def test_preserve_boolean_options(self):
        code = self.prove("""let failed (a : bool option iarray) =
  Stdlib.Iarray.find_opt (fun x -> match x with Some b -> not b | None -> false) a""")
        self.assertIn("Found.correct", code)
        self.assertIn("Found.Plan (Option Bool)", code)


if __name__ == "__main__":
    unittest.main()
