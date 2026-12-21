"""Relate direct and parallel computations without running a reference at runtime."""
import unittest

import derive
from diagnostics import Issue
from test_parallel import ParallelCase, TEMPLATE

DIRECT = """let direct (a : int iarray) = Iarray.map (fun n -> n) a
"""
SAME = "[@@vox.same_as direct]\n"
GUARDED = """let positive width (_ : int iarray) = width > 0
let direct w (a : int iarray) =
  Iarray.mapi (fun i _ -> i / w) a
[@@vox.requires positive]
let transform w (a : int iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> i / w)
[@@vox.requires positive]
""" + SAME


def pooled(source):
    return source.replace("transform ", "transform pool ~jobs ~grain ").replace(
        "~jobs:4 ~grain:8", "~pool ~jobs ~grain")


class Reference(ParallelCase):
    def prove(self, source):
        return self.program(source).prove(None, derive.Budget(4096))

    def fault(self, source, kind):
        with self.assertRaises(Issue) as failed:
            self.prove(source)
        issue = failed.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(issue.detail["fault"]["kind"], kind)
        return issue.detail

    def test_reference_in_actual_statement(self):
        for base in (DIRECT + TEMPLATE + SAME, GUARDED):
            for pool in (False, True):
                with self.subTest(base=base, pool=pool):
                    module = self.program(pooled(base) if pool else base)
                    record = module.model()
                    original = module.functions["direct"][0]
                    marker = record["contracts"]["transform"]["same_as"]
                    self.assertEqual(marker["uid"], original["uid"])
                    self.assertEqual(record["automatic"]["Code.contract_transform"], "transform")
                    code = module.prove(None, derive.Budget(4096))["Code.antt"].decode()
                    theorem = "AllSettings" if pool else "Verified"
                    self.assertIn(f"Reference.{theorem} (transform", code)
                    self.assertIn(" (direct lo₀ hi₀", code)
                    goal = record["goals"]["transform"]
                    self.check_template(goal)
                    self.assertIn("Reference.matches (direct", goal["goal"])
                    support = record["support"]["Code/Reference.antt"]
                    self.assertEqual("Parallel.AllSettings" in support, pool)
                    self.assertIn(".0 ≡ original.0", support)
                    self.assertIn("sameCell", support)

    def test_different_argument_names_and_local_shadowing(self):
        reference = DIRECT.replace("a :", "items :").replace("n -> n) a", "i -> i) items")
        self.prove(reference + TEMPLATE + SAME)

    def test_must_use_the_same_length_source(self):
        text = DIRECT + TEMPLATE.replace("Iarray.length a", "Iarray.length b") + SAME
        text = text.replace("(a : int iarray)", "(a : int iarray) (b : int iarray)")
        with self.assertRaisesRegex(Issue, "same input array"):
            self.prove(text)

    def test_wrong_array_for_the_value(self):
        text = DIRECT + TEMPLATE.replace("Iarray.get a", "Iarray.get b") + SAME
        text = text.replace("(a : int iarray)", "(a : int iarray) (b : int iarray)")
        self.fault(text, "bounds")

    def test_dispatch_does_not_change_a_wrong_answer(self):
        text = DIRECT + TEMPLATE.replace("Iarray.get a i", "0") + SAME
        for source in (text, pooled(text)):
            bad = self.fault(source, "difference")
            self.assertEqual(bad["fault"]["reference"], "direct")
            self.assertNotEqual(bad["fault"]["expected"], 0)
            self.assertEqual(bad["observed"], {"value": 0})
            self.assertEqual(bad["inputs"][0]["length"], 1)

    def test_success_is_required(self):
        bad = TEMPLATE.replace("Iarray.get a i", 'if i = 0 then invalid_arg "no" else Iarray.get a i')
        self.prove(DIRECT + bad)
        self.fault(DIRECT + bad + SAME, "raised")

    def test_first_difference_in_the_middle(self):
        code = TEMPLATE.replace("Iarray.get a i", "if i < 2 then Iarray.get a i else 0")
        bad = self.fault(DIRECT + code + SAME, "difference")
        self.assertEqual((bad["inputs"][0]["length"], bad["fault"]["position"]), (3, 2))

    def test_optional_tag_is_not_the_payload(self):
        text = TEMPLATE.replace("Iarray.get a i", "Some false")
        bad = self.fault((DIRECT + text + SAME).replace("int iarray", "bool option iarray"), "difference")
        self.assertEqual(bad["observed"], {"value": {"tag": "Some", "value": False}})
        self.assertNotEqual(bad["fault"]["expected"], bad["observed"]["value"])

    def test_new_endpoint(self):
        plus = TEMPLATE.replace("Iarray.get a i", "1 + Iarray.get a i")
        self.fault(DIRECT + plus + SAME, "overflow")

    def test_elements(self):
        for ty in ("int", "bool", "int option", "bool option"):
            with self.subTest(ty=ty):
                self.prove((DIRECT + TEMPLATE + SAME).replace("int iarray", ty + " iarray"))

    def test_distinct_booleans(self):
        cases = (("bool", "false"), ("bool option", "(None : bool option)"), ("int option", "Some 1"))
        for ty, result in cases:
            with self.subTest(ty=ty):
                bad = TEMPLATE.replace("Iarray.get a i", result)
                d = self.fault((DIRECT + bad + SAME).replace("int iarray", ty + " iarray"), "difference")
                self.assertNotEqual(d["observed"]["value"], d["fault"]["expected"])

    def test_refuse_a_weaker_or_stronger_guard(self):
        before, after = GUARDED.split("let transform")
        for source in (before.replace("[@@vox.requires positive]", "") + "let transform" + after,
                       before + "let transform" + after.replace("[@@vox.requires positive]", "")):
            with self.assertRaisesRegex(Issue, "same precondition"):
                self.program(source)

    def test_reference_shape(self):
        for source in (TEMPLATE + SAME + DIRECT,
                       DIRECT + DIRECT.replace("direct", "transform") + SAME,
                       TEMPLATE.replace("transform", "direct") + TEMPLATE + SAME,
                       DIRECT + TEMPLATE.replace("Iarray.get a i", "true") + SAME,
                       DIRECT + TEMPLATE.replace("transform ", "transform (n : int) ") + SAME,
                       DIRECT + TEMPLATE + SAME + "[@@vox.ensures_each direct]"):
            with self.subTest(source=source), self.assertRaises(Issue) as failed:
                self.program(source)
            self.assertEqual(failed.exception.code, "V301")

    def test_reject_wrong_polarity_on_boolean_input(self):
        base = (DIRECT + TEMPLATE + SAME).replace("int iarray", "bool iarray")
        self.prove(base.replace("Iarray.get a i", "if Iarray.get a i then true else false"))
        self.fault(base.replace("Iarray.get a i", "if Iarray.get a i then false else true"), "difference")


if __name__ == "__main__":
    unittest.main()
