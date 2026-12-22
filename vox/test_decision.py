"""Both directions of universal and existential short-circuit checks."""
import itertools
import unittest

import derive
from diagnostics import Issue
from machine_example import Evaluator
from machine_goal import Goal
from test_search import array
from test_traversal import ArrayProgram

SAMPLE = """let sound (xs : int iarray) i =
  0 <= i && i < Iarray.length xs && 0 <= Iarray.get xs i

let good (xs : int iarray) = Iarray.for_all (fun x -> x >= 0) xs
[@@vox.test sound]

let fault (xs : int iarray) =
  Iarray.exists (fun x -> x < 0) xs

let has (xs : int iarray) = Iarray.exists (fun n -> 0 <= n) xs
[@@vox.test sound]

let zero x = x = 0
let silent (xs : int iarray) = Iarray.for_all zero xs
"""


class Decision(ArrayProgram):
    def test_two_search_modes(self):
        mod = self.program(SAMPLE)
        model = mod.model()
        self.assertNotIn("parallel", model)
        calls = model["searches"]["calls"]
        self.assertEqual(calls["good"]["operation"], "Iarray.for_all")
        self.assertEqual(calls["has"]["operation"], "Iarray.exists")
        self.assertNotEqual(calls["has"]["declaration"], calls["good"]["declaration"])
        self.assertIn("Code/Search.antt", model["support"])
        self.assertIn("Code/Decision.antt", model["support"])
        self.assertNotIn("Code/Found.antt", model["support"])
        self.assertEqual(model["contracts"]["good"]["test"]["uid"], mod.functions["sound"][0]["uid"])
        code = mod.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertIn("Decision.verify (good", code)
        self.assertIn("Decision.correct (fault", code)
        goal = Goal(mod.functions["has"][0], mod.target)
        self.assertIn('"vox.Code.Decision.Verified"', goal.expected)
        self.assertIn('"vox.Code.run₀_sound"', goal.expected)
        self.assertIn("Decision.Checks", goal.manual()["goal"])
        self.assertEqual(goal.manual()["template"].count("?"), 1)

    def test_all_short_arrays(self):
        mod = self.program(SAMPLE)
        for n in range(5):
            for xs in itertools.product((-1, 0, 1), repeat=n):
                checks = dict(good=all(x >= 0 for x in xs), fault=any(x < 0 for x in xs),
                              has=any(x >= 0 for x in xs), silent=all(x == 0 for x in xs))
                for name, expected in checks.items():
                    run = Evaluator(mod)
                    result = run.replay(mod.functions[name][0], [array(*xs)])
                    self.assertIs(result["value"], expected)
                    self.assertEqual(run.errors, [])

    def test_two_routes_to_a_wrong_answer(self):
        for old, new, actual in (("x >= 0", "x > 0", False),
                                  ("0 <= Iarray.get xs i", "0 < Iarray.get xs i", True),
                                  ("0 <= n", "0 < n", False)):
            d = self.witness(SAMPLE.replace(old, new), "test")
            self.assertIs(d["observed"]["value"], actual)
            self.assertIs(d["fault"]["expected"], not actual)
            self.assertEqual(d["fault"]["searchIndex"], 0)

    def test_only_reached_exceptions(self):
        for mode, initial in (("exists", 1), ("for_all", -1)):
            mod = self.program(f"let f (a : int iarray) = Iarray.{mode} (fun n -> 1 / n > 0) a")
            fn = mod.functions["f"][0]
            run = Evaluator(mod)
            self.assertEqual(run.replay(fn, [array(initial, 0)]), dict(value=mode == "exists"))
            self.assertFalse(run.errors)
            run = Evaluator(mod)
            self.assertEqual(run.replay(fn, [array(-initial, 0)]), dict(exception="Division_by_zero"))
            self.assertEqual(run.errors[0][1]["searchIndex"], 1)

    def test_distinct_local_tests_with_identical_answers(self):
        for src in ("""let must_see (xs : int iarray) i = i > 1
let f (xs : int iarray) = Iarray.for_all (fun _ -> false) xs
[@@vox.test must_see]
""", """let initial (_ : int iarray) i = i = 0
let f (xs : int iarray) = Iarray.exists (fun _ -> true) xs
[@@vox.test initial]
"""):
            with self.assertRaises(Issue) as failure:
                self.prove(src)
            self.assertEqual(failure.exception.code, "V302")

    def test_refuse_false_property_and_wrong_contract(self):
        expr = "let f (xs : int iarray) = Iarray.exists (fun _ -> false) xs"
        for bad in (expr + " [@@vox.check]", SAMPLE.replace("test sound", "first sound"),
                    SAMPLE + expr + " [@@vox.ensures sound]",
                    SAMPLE + expr.replace("exists", "find_opt") + " [@@vox.test sound]",
                    SAMPLE + "let f xs = if good xs then 0 else 1",
                    SAMPLE + "let f (xs : int iarray) = 0 [@@vox.requires fault]",
                    "let f (xs : bool iarray) = Iarray.for_all (fun x -> print_endline \"ok\"; x) xs"):
            with self.subTest(bad=bad), self.assertRaises(Issue):
                self.program(bad)

    def test_guarded_test(self):
        src = """let positive d (_ : int iarray) = d > 0
let f d (xs : int iarray) = Iarray.exists (fun n -> n / d > 0) xs
[@@vox.requires positive]
"""
        self.assertIn("Decision.correct", self.prove(src))
        self.witness(src.split("[@@")[0], "division_by_zero")

    def test_optional_boolean_values(self):
        self.assertIn("Decision.correct", self.prove("""let f (xs : bool option iarray) =
  Stdlib.Iarray.for_all (fun x -> match x with Some b -> b | None -> false) xs"""))


if __name__ == "__main__":
    unittest.main()
