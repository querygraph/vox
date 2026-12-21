"""Read each standard array operation by identity and verify its real callback."""
import unittest

import derive
from diagnostics import Issue
import machine
import module_api
import user_program
from test_programs import Capture

COPY = """let correct (a : int iarray) i v =
  0 <= i && i < Iarray.length a && v = Iarray.get a i
let copy (a : int iarray) =
  Iarray.mapi (fun _ x -> x) a
[@@vox.ensures_each correct]
"""


class ArrayProgram(Capture):
    def program(self, source):
        report = dict(intBits=31, arrayLimit=4000, declarations=self.inspect(source))
        return machine.Module(self.file.name, report, module_api.declarations(self.file.name, report))

    def prove(self, source):
        return self.program(source).prove(None, derive.Budget(4096))["Code.antt"].decode()

    def witness(self, source, kind):
        with self.assertRaises(Issue) as failure:
            self.prove(source)
        issue = failure.exception
        self.assertEqual(issue.code, "V110", issue.message)
        self.assertEqual(issue.detail["fault"]["kind"], kind)
        return issue.detail


class Traversals(ArrayProgram):
    def test_three_operations(self):
        source = COPY + """
let init (a : int iarray) = Iarray.init (Iarray.length a) (fun i -> Iarray.get a i)
[@@vox.ensures_each correct]
let id (x : int) = x
let map a = Stdlib.Iarray.map id a
[@@vox.ensures_each correct]"""
        module = self.program(source)
        model = module.model()
        self.assertNotIn("parallel", model)
        self.assertNotIn("Code/Parallel.antt", model["support"])
        self.assertEqual(module_api.conditions(model)["traversals"], model["traversals"])
        calls = model["traversals"]["calls"]
        self.assertEqual({fn: c["operation"] for fn, c in calls.items()},
                         dict(init="Iarray.init", copy="Iarray.mapi", map="Iarray.map"))
        self.assertEqual(len({c["declaration"] for c in calls.values()}), 3)
        for call in calls.values():
            self.assertFalse({"jobs", "pool", "grain"} & call.keys())
            self.assertEqual(call["lengthParameter"], 0)
        proof = module.prove(None, derive.Budget(4096))["Code.antt"].decode()
        self.assertEqual(proof.count("Direct.Verified "), 3)
        self.assertEqual(proof.count("Direct.verify "), 3)
        self.assertNotIn("Parallel.", proof)

    def test_same_index_on_an_immutable_input(self):
        self.prove("""let copy (a : int iarray) =
  Iarray.mapi (fun i x -> x = Iarray.get a i) a [@@vox.check]""")
        bad = self.witness("""let copy (a : int iarray) (b : int iarray) =
  Iarray.mapi (fun i x -> i >= Iarray.length b || x = Iarray.get b i) a
[@@vox.check]""", "property")
        self.assertNotEqual(*bad["inputs"])
        self.assertEqual(bad["observed"], {"value": False})

    def test_outer_slot_does_not_capture_the_callback(self):
        self.prove("""let compare i (a : int iarray) =
  Iarray.mapi (fun i x -> assert (i >= 0); x) a""")
        bad = self.witness("""let compare i (a : int iarray) =
  Iarray.map (fun x -> assert (i >= 0); x) a""", "assertion")
        self.assertLess(bad["inputs"][0], 0)

    def test_ignoring_a_result_keeps_the_obligation(self):
        for body in ("fun i -> let _ = i + 1 in 0", "succ", "Int.succ"):
            with self.subTest(body=body):
                bad = self.witness("let f a = Iarray.map (" + body + ") a", "overflow")
                self.assertEqual(bad["fault"]["position"], 0)
                self.assertEqual(bad["inputs"][0]["cells"][0]["value"], 2**30 - 1)

    def test_option_map(self):
        self.prove("""let f (a : int option iarray) =
  Iarray.map (fun x -> if Option.is_some x then Option.get x else 0) a""")
        self.witness("let f (a : int option iarray) = Iarray.map (fun x -> Option.get x) a",
                     "option_get")

    def test_wrong_length(self):
        bad = self.witness("""let f (a : int iarray) (b : int iarray) =
  Iarray.init (Iarray.length b) (fun i -> Iarray.get a i)""", "bounds")
        self.assertEqual([v["length"] for v in bad["inputs"]], [0, 1])

    def test_postcondition_includes_published_position(self):
        bad = self.witness(COPY.replace("fun _ x -> x", "fun i _ -> i"), "postcondition")
        self.assertEqual(bad["fault"]["position"], bad["observed"]["value"])
        self.assertEqual(bad["fault"]["predicate"], "correct")

    def test_small_linear_witness(self):
        bad = self.witness("""let f n (a : int iarray) =
  Iarray.mapi (fun i x -> if i < Iarray.length a - n then 0 else x) a""", "overflow")
        self.assertEqual(bad["inputs"][1]["length"], 1)
        self.assertEqual(bad["fault"]["position"], 0)

    def test_empty_input_is_vacuous(self):
        self.prove("""let empty (a : int iarray) = Iarray.length a = 0
let f (a : int iarray) = Iarray.map (fun _ -> assert false; 0) a
[@@vox.requires empty]""")

    def test_only_named_or_fully_applied_callbacks(self):
        for source in (
                "let f (a : int iarray) = Iarray.map (fun x -> print_int x; x) a",
                "let f (a : int iarray) = Iarray.init (Iarray.length a + 1) (fun i -> i)",
                "let f a = Iarray.map succ (Iarray.map succ a)",
                "let f a = Iarray.map (max 0) a",
                "let f fn (a : int iarray) = Iarray.map fn a",
                "let f a = Iarray.map (fun x -> invalid_arg \"no\"; x) a"):
            with self.subTest(source=source), self.assertRaises(Issue):
                self.prove(source)

    def test_manual_entry(self):
        goal = self.program(COPY).model()["goals"]["copy"]
        self.assertIn("Direct.Safe", goal["goal"])
        self.assertIn("Direct.verify", goal["goal"])
        self.assertIn("Direct.Verified", goal["goal"])
        self.assertEqual(user_program.manual(goal["template"]), {"copy"})
        self.assertEqual(goal["template"].count("?"), 1)
        self.assertIn("λ i live. ?", goal["template"])


if __name__ == "__main__":
    unittest.main()
