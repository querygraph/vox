"""Exercise machine contracts over typed native input."""
import unittest

import derive
import diagnostics
import machine
from test_programs import Capture


class Machine(Capture):
    def machine(self, source):
        ds = self.inspect(source)
        return machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), ds)

    def test_signed_machine(self):
        result = self.machine("""let up i = if i < max_int then i + 1 else i
let down i = if i > min_int then i - 1 else i
let circular i = (i + 1 [@vox.wrap])
let ok i = up i >= i [@@vox.check]
let earlier xs i d =
  if i > 0 && i <= Iarray.length xs then Iarray.get xs (i - 1) else d""").model()
        self.assertEqual(result["target"], dict(intBits=31, arrayLimit=4000,
                                                minimum=-(2**30), maximum=2**30 - 1))
        self.assertEqual(set(result["automatic"]), {"Code.safe_up", "Code.safe_down",
                         "Code.safe_circular", "Code.check_ok", "Code.safe_earlier"})
        for op in ["inc", "dec", "wrapInc", "choose", "read", "size", "bind"]:
            self.assertIn("Machine." + op, result["code"])
        self.assertIn("Index buf.0 i", result["support"]["Code/Machine.antt"])

    def test_machine_resolution(self):
        cases = [
            "let f a i = Array.get a i",
            "let f a i = Iarray.unsafe_get a i",
            "let f x y = x + y",
            "let ( + ) a b = a - b\nlet f x = x + 1",
            "let ( < ) a b = a > b\nlet f x = x < 0",
            "let f (x : bool) = x <= true",
            "let f x = if x = 0 then failwith \"zero\" else x",
            "let f i = i + 1 [@@vox.check]",
            "let f i = (i < 0 [@vox.wrap])",
            "let f i = i + (1 [@vox.wrap])",
            "let f i = (i + 1 [@vox.wrap x])",
            "let f i = (i + 1 [@vox.wrap] [@vox.wrap])",
            "let f i = i + 1 [@@vox.wrap]",
            "let f i = (i + 1 [@vox.typo])",
            "let f i = Int.succ i",
            "type int = A | B\nlet f x = x + 1",
        ]
        for source in cases:
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue):
                self.machine(source)

    def test_local_maximum_and_unused_values(self):
        data = self.machine("let f (max_int : int) = let _ = max_int + 1 in false")
        body = data.functions["f"][1]
        self.assertEqual((body.op, body.args[0].op, body.args[0].args[0].op),
                         ("bind", "inc", "var"))
        self.assertIn("Machine.bind (Machine.inc", data.code())

    def test_executed_path(self):
        valid = """let clip i = if i < max_int then i + 1 else i
let undo i = if i > min_int then i - 1 else i
let forward i = clip i >= i [@@vox.check]
let last i = i = max_int || i + 1 > i [@@vox.check]
let impossible i = if i < min_int then max_int + 1 else i
let shadow i = let i = 0 in i + 1
let bump i = (i + 1 [@vox.wrap])
let back i = (i - 1 [@vox.wrap])
let returns i = back (bump i) = i [@@vox.check]
let front a = if Iarray.length a = 0 then 0 else Iarray.get a 0
let value a = clip (front a)
let cell a i =
  if 0 <= i && i < Iarray.length a then
    let c = Iarray.get a i in c || not c
  else true [@@vox.check]"""
        m = self.machine(valid)
        self.assertEqual(len(m.automatic), 12)
        self.assertEqual([s["operation"] for s in m.wraps], ["inc", "dec"])
        terms = m.prove(None, derive.Budget(100))
        for key in ["Code.safe_impossible", "Code.check_returns", "Code.safe_front", "Code.check_cell"]:
            claim = key.split(".")[-1]
            self.assertIn(f"pub {claim} :".encode(), terms["Code.antt"])
        self.assertIn(b"Machine.impossible", terms["Code.antt"])
        with self.assertRaisesRegex(diagnostics.Issue, "more execution paths"):
            m.prove(None, derive.Budget(1))

    def test_bad_operation(self):
        for source in [
            "let f i = if i <= max_int then i + 1 else i",
            "let f i = if i >= min_int then i - 1 else i",
            "let f i = let _ = i + 1 in true",
            "let f i = i + 1 - 1 = i [@@vox.check]",
            "let f i = if i < max_int then i + 1 + 1 else i",
            "let f i = i + 1 > i || i = max_int [@@vox.check]",
            "let f i = (i + 1 [@vox.wrap]) > i [@@vox.check]",
            "let f i = i < max_int [@@vox.check]",
            "let f a i x = if i < Iarray.length a then Iarray.get a i else x",
            "let f a i x = if i >= 0 && i <= Iarray.length a then Iarray.get a i else x",
            "let f a b i x = if i >= 0 && i < Iarray.length a then Iarray.get b i else x",
            "let f a = let _ = Iarray.get a 0 in true",
        ]:
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue) as error:
                self.machine(source).prove(None, derive.Budget(100))
            self.assertEqual(error.exception.code, "V110")

    def test_witness_inputs(self):
        for program, expected in [
            ("i = i + 1", [2**30 - 1]),
            ("i = i - 1", [-(2**30)]),
            ("i = if i <= 0 then 0 else i + 1", [2**30 - 1]),
            ("(i:int) b = not b [@@vox.check]", [0, True]),
            ("a = if Iarray.length a = 0 then 0 else Iarray.get a 0 + 1",
             [dict(length=1, default=0, cells=[dict(index=0, value=2**30 - 1)])])
        ]:
            with self.subTest(program=program), self.assertRaises(diagnostics.Issue) as error:
                self.machine("let f " + program).prove(None, derive.Budget(100))
            self.assertEqual(error.exception.detail["inputs"], expected)

    def test_unwitnessed_goal(self):
        # The general statement allows cap = hi. The captured target
        # used here precludes that case. Never report a native failure.
        with self.assertRaises(diagnostics.Issue) as error:
            self.machine("let f a = Iarray.length a < max_int [@@vox.check]").prove(None, derive.Budget(20))
        self.assertEqual(error.exception.code, "V302")
        self.assertNotIn("inputs", error.exception.detail)

    def test_machine_audit(self):
        m = self.machine("let move i = if i > min_int then i - 1 else i")
        check = "Code.safe_move"
        good = machine.Goal(m.functions["move"][0]).expected
        m.audit(m.automatic, {check:good})
        for bad in (good.replace("Fits", "Le"), good.replace("move", "moved"), good + " → T"):
            with self.assertRaisesRegex(ValueError, "predicate"):
                m.audit(m.automatic, {check:bad})
        with self.assertRaisesRegex(ValueError, "postcondition"):
            m.audit({"law_move":"move"}, {"law_move":good + " → T"})

    def test_target(self):
        for target in [dict(intBits=0, arrayLimit=1), dict(intBits=63, arrayLimit=-1),
                       dict(intBits=31, arrayLimit=1 << 30), dict(intBits=True, arrayLimit=1),
                       dict(intBits=31, arrayLimit=20, signature=dict(intBits=63, arrayLimit=20))]:
            with self.subTest(target=target), self.assertRaises(ValueError):
                machine.target(target)


if __name__ == "__main__":
    unittest.main()
