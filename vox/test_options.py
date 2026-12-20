"""The presence bit and payload are one observed value on each path."""
import unittest

import derive
from diagnostics import Issue
import machine
from machine_types import BOOL, INT, MAYBE_INT, instance
from test_programs import Capture

GET = """let lookup xs i =
  if i >= 0 && i < Iarray.length xs then Some (Iarray.get xs i) else None
let present = function None -> false | Some _ -> true
let exact xs i = present (lookup xs i) = (i >= 0 && i < Iarray.length xs)
[@@vox.check]
"""
REPEATED = """let agrees (a : int option iarray) i j =
  if i < 0 || i >= Iarray.length a || j < 0 || j >= Iarray.length a then true
  else
    let x = Iarray.get a i in
    let y = Iarray.get a j in
    i <> j ||
    (match x with
     | None -> (match y with None -> true | Some _ -> false)
     | Some m -> (match y with Some n -> m = n | None -> false))
[@@vox.check]
"""


class Options(Capture):
    def program(self, source):
        return machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), self.inspect(source))

    def code(self, text, cases=4096):
        return self.program(text).prove(None, derive.Budget(cases))["Code.antt"].decode()

    def witness(self, text, kind):
        with self.assertRaises(Issue) as failure:
            self.code(text)
        problem = failure.exception
        self.assertEqual((problem.code, problem.detail["fault"]["kind"]), ("V110", kind))
        return problem.detail

    def test_generated_cases(self):
        code = self.code(GET)
        self.assertIn("Machine.Calc (Option A₀)", code)
        self.assertIn("Choice.absent A₀", code)
        self.assertIn("Choice.branch", code)
        self.assertIn("safe_present {A₀ = A₀}", code)
        self.assertIn("pub check_exact", code)
        result = self.program("let ok (_ : int) : 'a option = None").model()
        self.assertIn("ok {A₀ = A₀}", result["goals"]["ok"]["goal"])
        self.assertEqual(set(result["support"]), {"Code/Machine.antt", "Code/Choice.antt"})

    def test_bound_payload(self):
        program = self.program("let step = function None -> None | Some x -> Some x\n"
                               "let next x = step (Some (if x < max_int then x + 1 else x))")
        self.assertIn("Choice.valid lo₀ hi₀", program.goal("next")["goal"])
        proof = self.code("let keep (x : int option) (_ : bool option) = x", 4)
        self.assertIn("Choice.valid lo₀ hi₀ p₀", proof)
        self.assertIn("(some p₀)", proof)
        with self.assertRaises(Issue) as limit:
            self.code("let keep (x : int option) (_ : bool option) = x", 3)
        self.assertEqual(limit.exception.code, "V402")

    def test_repeated_reads(self):
        for ty in ("int", "bool"):
            with self.subTest(ty=ty):
                code = self.code(REPEATED.replace("int option", ty + " option"))
                for lemma in ("Choice.observe", "Choice.agree", "Choice.different"):
                    self.assertIn(lemma, code)
                read = self.code(f"""let load (a : {ty} option iarray) i =
  if i >= 0 && i < Iarray.length a then Iarray.get a i else None""")
                self.assertEqual("Choice.bounded" in read, ty == "int")

    def test_presence_without_reading(self):
        code = self.code("""let present (xs : 'a option iarray) i =
  if 0 <= i && i < Iarray.length xs then
    match Iarray.get xs i with Some _ -> true | None -> false
  else false""")
        self.assertIn("Choice.observe", code)
        self.assertNotIn("Choice.valid", code)

    def test_concrete_faults(self):
        bad = self.witness("let step = function None -> None | Some i -> Some (i + 1)", "overflow")
        self.assertEqual(bad["inputs"], [{"tag": "Some", "value": 2**30 - 1}])
        self.assertEqual(bad["observed"]["value"], {"tag": "Some", "value": -(2**30)})
        bad = self.witness("let f i = let _ = Some (i + 1) in None", "overflow")
        self.assertEqual(bad["observed"]["value"], {"tag": "None"})
        bad = self.witness("""let f a =
  Iarray.length a = 0 ||
  (match Iarray.get a 0 with None -> false | Some x -> x >= min_int) [@@vox.check]""", "property")
        self.assertEqual(bad["inputs"], [dict(length=1, default={"tag": "None"}, cells=[])])
        bad = self.witness("""let f a =
  if Iarray.length a = 0 then None else
    match Iarray.get a 0 with None -> None | Some x -> Some (x + 1)""", "overflow")
        self.assertEqual(bad["inputs"][0]["cells"], [
            dict(index=0, value={"tag": "Some", "value": 2**30 - 1})])
        self.witness(GET.replace("i < Iarray", "i <= Iarray"), "bounds")

    def test_uniform_types(self):
        a = ["param", 0]
        opt = ["data", "option", a]
        signature = dict(inputs=[a, opt], output=opt, arity=1)
        self.assertEqual(instance(signature, [INT, MAYBE_INT], MAYBE_INT), (INT,))
        for args in ([INT], [BOOL, MAYBE_INT], [INT, ["data", "option", BOOL]]):
            with self.subTest(types=args):
                self.assertIsNone(instance(signature, args, MAYBE_INT))
        self.assertIsNone(instance(signature, [INT, MAYBE_INT], BOOL))

    def test_unsupported(self):
        for text in [
            "let f (x : int option option) = x",
            "let f (x : int iarray option) = x",
            "let f = function Some (x, y) -> x + y | None -> 0",
            "let f (x : int) = function Some y -> y | _ -> x",
            "let f x = Some x [@@vox.check]\nlet g x = x + 1",
            "let f a = if Iarray.length a = 0 then None else Some a",
            "let f (a : int option option iarray) i = Iarray.get a i",
        ]:
            with self.subTest(text=text), self.assertRaises(Issue) as failure:
                self.code(text)
            self.assertEqual(failure.exception.code, "V201")


if __name__ == "__main__":
    unittest.main()
