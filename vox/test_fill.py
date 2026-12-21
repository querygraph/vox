"""Match a complete series of private writes to its typed result."""
import unittest

from diagnostics import Issue
from machine_goal import Goal
import machine
import machine_parallel
import module_api
from test_traversal import ArrayProgram

COPY = """let correct (xs : int iarray) i v =
  0 <= i && i < Iarray.length xs && v = Iarray.get xs i
let copy (xs : int iarray) =
  let out = Array.make (Iarray.length xs) 0 in
  for i = 0 to Iarray.length xs - 1 do
    out.(i) <- Iarray.get xs i
  done;
  Iarray.of_array out
[@@vox.ensures_each correct]"""
STORE = "out.(i) <- Iarray.get xs i"

FLAGS = """let f initial (xs : bool iarray) =
  let out = Stdlib.Array.make (Iarray.length xs) initial in
  for i = 0 to Iarray.length xs - 1 do
    assert (i < Iarray.length xs);
    if Iarray.get xs i then out.(i) <- true
    else Stdlib.Array.set out i true
  done;
  Stdlib.Iarray.of_array out
[@@vox.check]"""


class Fill(ArrayProgram):
    def test_claim_and_footprint(self):
        mod = self.program(COPY)
        model = mod.model()
        conditions = module_api.conditions(model)
        self.assertNotIn("parallel", conditions)
        self.assertNotIn("folds", conditions)
        self.assertIn("Code/Fill.antt", model["support"])
        self.assertIn("Code/Interval.antt", model["support"])
        self.assertNotIn("Code/Fold.antt", model["support"])
        self.assertNotIn("Code/Iteration.antt", model["support"])
        calls = conditions["traversals"]["calls"]
        call = calls["copy"]
        self.assertEqual(call["lengthParameter"], 0)
        self.assertEqual(call["operation"], "Array.set")
        self.assertEqual(call["initial"]["value"], 0)
        self.assertEqual(len(call["storage"]["writes"]), 1)
        self.assertEqual(set(call["storage"]), {"create", "writes", "loop", "return"})
        fn, _ = mod.functions["copy"]
        goal = Goal(fn, mod.target)
        self.assertIn('"vox.Code.Fill.Verified"', goal.expected)
        self.assertIn('"vox.Code.correct"', goal.expected)
        self.assertEqual(goal.manual()["template"].count("?"), 1)
        self.assertIn("Fill.verify ", self.prove(COPY))

    def test_store_and_reference_declarations_differ(self):
        mod = self.program(COPY)
        end = Goal(mod.functions["copy"][0], mod.target).expected
        law = machine_parallel.law
        self.assertTrue(law(end, "copy", direct=True, fill=True))
        self.assertFalse(law(end, "copy", direct=True))
        self.assertFalse(law(end, "correct", direct=True, fill=True))
        self.assertFalse(law(end.replace("Fill.Verified", "Direct.Verified"),
                             "copy", direct=True, fill=True))

    def test_arbitrary_initial_value_and_all_paths(self):
        mod = self.program(FLAGS)
        call = mod.model()["traversals"]["calls"]["f"]
        self.assertEqual(call["initial"]["slot"], 0)
        self.assertEqual(len(call["storage"]["writes"]), 2)
        self.assertIn("Fill.verify ", self.prove(FLAGS))
        missing = FLAGS.replace("set out i true", "set out i false")
        self.assertEqual(self.witness(missing, "property")["fault"]["position"], 0)
        bad = FLAGS.replace("i < Iarray.length xs", "i + 1 < Iarray.length xs")
        self.assertEqual(self.witness(bad, "assertion")["fault"]["position"], 0)

    def test_indices_arithmetic_and_results(self):
        for code, kind in (("Iarray.get xs (i+1)", "bounds"),
                           ("Iarray.get xs i + 1", "overflow"),
                           ("0", "postcondition")):
            with self.subTest(code=code):
                src = COPY.replace(STORE, "out.(i) <- " + code)
                error = self.witness(src, kind)
                self.assertEqual(error["inputs"][0]["length"], 1)
                self.assertEqual(error["fault"]["position"], 0)
        src = COPY.replace(STORE, "let r = Iarray.get xs i in out.(i) <- r")
        self.assertIn("Fill.verify ", self.prove(src.replace("xs) 0 in", "xs) min_int in")))

    def test_owner_is_the_private_binding(self):
        for replacement in ("let out = Array.copy out in " + STORE,
                            "let alias = out in " + STORE,
                            "let a = Iarray.of_array out in out.(i) <- Iarray.get a i",
                            "let a = Array.make 1 0 in a.(i) <- 0",
                            "out.(i) <- out.(i)", "out.(i) <- (out.(i) <- 0; 0)",
                            "let i = 0 in " + STORE, STORE + "; " + STORE,
                            "if i > 0 then " + STORE,
                            "if i > 0 then " + STORE + " else ()", "()"):
            with self.subTest(replacement=replacement), self.assertRaises(Issue) as caught:
                self.program(COPY.replace(STORE, replacement))
            self.assertEqual(caught.exception.code, "V201")

    def test_whole_range_and_publication(self):
        for old, new in (("out.(i)", "out.(0)"), ("out.(i)", "out.(i+0)"),
                         ("xs) 0", "xs + 1) 0"), ("xs - 1", "xs"),
                         ("0 to", "1 to"), ("xs) 0", "xs) (Iarray.get xs 0)"),
                         ("Iarray.of_array out", "xs"),
                         ("Iarray.of_array out", "Iarray.of_array (Array.copy out)"),
                         ("Iarray.of_array out", "out.(0) <- 1; Iarray.of_array out")):
            with self.subTest(new=new), self.assertRaises(Issue) as caught:
                self.program(COPY.replace(old, new))
            self.assertEqual(caught.exception.code, "V201")
        other = COPY.replace("let copy", "let copy (ys : int iarray)").replace(
            "xs - 1", "ys - 1").split("[@@")[0]
        with self.assertRaisesRegex(Issue, "same input"):
            self.program(other)

    def test_storage_metadata_is_required(self):
        ds = self.inspect(COPY)
        del ds[-1]["body"]["storage"]
        with self.assertRaisesRegex(Issue, "complete series"):
            machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), ds)


if __name__ == "__main__":
    unittest.main()
