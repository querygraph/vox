"""First-match semantics and reached operations in an immutable search."""
import unittest

import derive
from diagnostics import Issue
from machine_example import Evaluator
from machine_goal import Goal
import module_api
from test_traversal import ArrayProgram

PROGRAM = """let above limit (xs : int iarray) i =
  i >= 0 && i < Iarray.length xs && Iarray.get xs i > limit

let first_above (limit : int) (xs : int iarray) =
  Iarray.find_index (fun x -> limit < x) xs
[@@vox.first above]

let below_zero x = x < 0
let first_negative (xs : int iarray) =
  Iarray.find_index below_zero xs
"""


def array(*items):
    return dict(length=len(items), default=0, cells=[dict(index=i, value=x) for i, x in enumerate(items)])


class Search(ArrayProgram):
    def test_capture_and_first_goal(self):
        mod = self.program(PROGRAM)
        model = mod.model()
        self.assertNotIn("parallel", model)
        self.assertNotIn("traversals", model)
        task = module_api.conditions(model)["searches"]
        self.assertEqual(set(task["calls"]), {"first_above", "first_negative"})
        self.assertIn("first hit", " ".join(task["assumptions"]))
        call = task["calls"]["first_above"]
        self.assertEqual(call["operation"], "Iarray.find_index")
        self.assertEqual(call["lengthParameter"], 1)
        self.assertEqual([x["parameter"] for x in call["captures"]], [0, 1])
        self.assertEqual(model["contracts"]["first_above"]["first"]["uid"], mod.functions["above"][0]["uid"])
        self.assertIn("Code/Search.antt", model["support"])
        self.assertIn("Code/Checked.antt", model["support"])
        self.assertNotIn("Code/Parallel.antt", model["support"])
        code = mod.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertIn("Search.verify (first_above", code)
        self.assertIn("Search.correct (first_negative", code)
        spec = Goal(mod.functions["first_above"][0], mod.target)
        self.assertIn('"vox.Code.Search.Verified"', spec.expected)
        self.assertIn('"vox.Code.run₀_above"', spec.expected)
        self.assertIn("Search.Checks", spec.manual()["goal"])
        self.assertEqual(spec.manual()["template"].count("?"), 1)

    def test_order_and_duplicates(self):
        mod = self.program(PROGRAM)
        fn = mod.functions["first_above"][0]
        for xs, expected in [((), None), ((0,), None), ((0, 2, 5, 2), 1), ((3, 2), 0), ((0, 0, 1), 2)]:
            run = Evaluator(mod)
            answer = run.replay(fn, [0, array(*xs)])
            hit = dict(tag="None") if expected is None else dict(tag="Some", value=expected)
            self.assertEqual(answer, dict(value=hit))
            self.assertFalse(run.errors)

    def test_one_wrong_element(self):
        for old, new, actual in (("limit < x", "limit <= x", "Some"), ("i > limit", "i >= limit", "None")):
            d = self.witness(PROGRAM.replace(old, new), "first")
            self.assertEqual(d["observed"]["value"]["tag"], actual)
            self.assertNotEqual(d["fault"]["expected"]["tag"], actual)
            self.assertEqual(d["fault"]["searchIndex"], 0)
            self.assertEqual(d["inputs"][1]["length"], 1)
            self.assertNotIn("position", d["fault"])

    def test_unreached_error_is_not_a_counterexample(self):
        src = """let f (xs : int iarray) =
  Iarray.find_index (fun x -> if x = 3 then true else 1 / x > 0) xs
"""
        mod = self.program(src)
        fn = mod.functions["f"][0]
        done = Evaluator(mod)
        self.assertEqual(done.replay(fn, [array(3, 0)]), dict(value=dict(tag="Some", value=0)))
        self.assertEqual(done.errors, [])
        failed = Evaluator(mod)
        self.assertEqual(failed.replay(fn, [array(-2, 0, 3)]), dict(exception="Division_by_zero"))
        self.assertEqual(failed.errors[0][1]["searchIndex"], 1)
        self.assertEqual(self.witness(src, "division_by_zero")["fault"]["searchIndex"], 0)

    def test_agreement_at_every_index_is_a_sufficient_condition(self):
        # Both searches find index zero on any nonempty input. A difference
        # in the second answer alone cannot be a failure of the whole call.
        code = """let before (xs : int iarray) i = i = 0
let ok (xs : int iarray) = Iarray.find_index (fun _ -> true) xs
[@@vox.first before]
"""
        with self.assertRaises(Issue) as failed:
            self.prove(code)
        self.assertEqual(failed.exception.code, "V302")
        self.assertNotIn("inputs", failed.exception.detail)
        self.assertIn("No failing search", failed.exception.message)

    def test_optional_and_boolean_cells(self):
        self.prove("""let find (xs : bool iarray) = Iarray.find_index (fun b -> b) xs
let first (xs : int option iarray) = Iarray.find_index (fun x -> Option.is_some x) xs
""")
        bad = "let f (xs : int option iarray) = Iarray.find_index (fun x -> Option.get x > 0) xs"
        self.assertEqual(self.witness(bad, "option_get")["fault"]["searchIndex"], 0)

    def test_contract_type_and_placement(self):
        for bad in (PROGRAM.replace("first above", "ensures above"),
                    PROGRAM.replace("first above", "first below_zero"),
                    PROGRAM.replace("first above", "ensures_each above"),
                    PROGRAM.replace("[@@vox.first above]", "") + "[@@vox.first above]",
                    "let p i = i > 0\nlet f n = n + 1\n[@@vox.first p]"):
            with self.subTest(bad=bad), self.assertRaises(Issue):
                self.program(bad)
        helper = PROGRAM + "let f xs = first_negative xs"
        with self.assertRaisesRegex(Issue, "entry point"):
            self.program(helper)

    def test_callback_guard_and_search_domain(self):
        src = """let nonzero d (_ : int iarray) = d > 0
let divisible d (xs : int iarray) =
  Iarray.find_index (fun x -> x / d = 1) xs
[@@vox.requires nonzero]
"""
        self.assertIn("Search.correct", self.prove(src))
        self.witness(src.split("[@@")[0], "division_by_zero")

    def test_require_complete_callback_and_known_array(self):
        for code in ("let f p (a : int iarray) = Iarray.find_index p a",
                     "let f (xs : int iarray) = Iarray.find_index (fun x -> x = 0) (Iarray.map Fun.id xs)",
                     "let f (xs : int iarray) = Option.get (Iarray.find_index (fun x -> x = 0) xs)",
                     "let f (xs : int iarray) = Iarray.find_index (fun _ -> print_endline \"!\"; true) xs"):
            with self.subTest(code=code), self.assertRaises(Issue):
                self.program(code)


if __name__ == "__main__":
    unittest.main()
