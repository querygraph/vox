"""Named predicates are obligations on both sides of each reached call."""
import unittest

import derive
from diagnostics import Issue
import lower
import machine
import machine_types
import module_api
from test_programs import Capture

STEP = """let room x = x < max_int
let advanced (x : int) y = y > x
let step (x : int) = x + 1
[@@vox.requires room]
[@@vox.ensures advanced]
"""
READ = """let valid xs i = 0 <= i && i < Iarray.length xs
let read xs i = Iarray.get xs i
let find xs i = if valid xs i then Some (read xs i) else None
"""
SIGNATURE = """val valid : 'a iarray -> int -> bool
val read : 'a iarray -> int -> 'a [@@vox.requires valid]
val find : 'a iarray -> int -> 'a option
"""


class Conditions(Capture):
    def module(self, source, signature=None):
        report = dict(intBits=31, arrayLimit=4000)
        if signature:
            declarations = self.inspect(signature, interface=True)
            report["signature"] = dict(declarations=declarations, **report)
        report["declarations"] = self.inspect(source)
        body = module_api.declarations(self.file.name, report)
        return machine.Module(self.file.name, report, body)

    def test_reuse_preserves_obligations(self):
        for source, kind in [
            ("let id (n : int) = n\nlet step n = id (Int.succ n)", "overflow"),
            ("let ok x = x >= 0\nlet id (n : int) = n [@@vox.requires ok]\nlet f n = id n", "precondition"),
            ("let id (n : int) = n\nlet f n = id n + 1", "overflow"),
            ("let zero (n : int) = 0\nlet right (n : int) x = x = n\n"
             "let f n = zero n [@@vox.ensures right]", "postcondition"),
            ("let zero (n : int) = 0\nlet f n = let a = zero n in assert (a = n); n", "assertion"),
        ]:
            with self.subTest(source=source):
                self.witness(source, kind)

    def code(self, *args):
        return self.module(*args).prove(None, derive.Budget(4096))["Code.antt"].decode()

    def witness(self, text, kind):
        with self.assertRaises(Issue) as failure:
            self.code(text)
        issue = failure.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(issue.detail["fault"]["kind"], kind)
        return issue.detail

    def test_different_obligations(self):
        code = self.code(STEP + "let saturate x = if room x then step x else x")
        self.assertIn("(Contract.require (room", code)
        self.assertIn("Contract.given (room", code)
        self.assertIn("Contract.returns (Machine.Fits", code)
        self.assertIn("pub contract_step", code)
        self.assertIn("pub safe_saturate", code)
        model = self.module(STEP).model()
        self.assertEqual(sorted(model["contracts"]), ["step"])
        self.assertEqual(set(model["contracts"]["step"]), {"requires", "ensures"})
        self.assertIn("Code/Contract.antt", model["support"])
        self.assertIn("proof_step : Code.Goal_step", model["goals"]["step"]["template"])

    def test_caller(self):
        bad = self.witness(STEP + "let unguarded x = step x", "precondition")
        self.assertEqual(bad["inputs"], [2**30 - 1])
        self.assertEqual(bad["observed"], {"value": -(2**30)})
        self.assertEqual(bad["fault"]["predicate"], "room")
        self.assertEqual(bad["fault"]["function"], "step")
        self.assertEqual(bad["fault"]["arguments"], bad["inputs"])

    def test_separate_distinct_observations(self):
        # The shortest array from the guard has length 1. A different
        # value can be observed only with two distinct positions.
        read = """let valid (xs : int iarray) i = 0 <= i && i < Iarray.length xs
let selected xs i v = valid xs i && Iarray.get xs i = v
let read (xs : int iarray) (i : int) = Iarray.get xs 0
[@@vox.requires valid] [@@vox.ensures selected]
"""
        sample = self.witness(read, "postcondition")
        xs, index = sample["inputs"]
        self.assertEqual((xs["length"], index), (2, 1))
        cells = {c["index"]: c["value"] for c in xs["cells"]}
        self.assertNotEqual(cells.get(index, xs["default"]), cells.get(0, xs["default"]))
        self.assertEqual(sample["observed"]["value"], cells.get(0, xs["default"]))

    def test_result(self):
        bad = self.witness(STEP.replace("= x + 1", "= x"), "postcondition")
        self.assertEqual(bad["inputs"], [0])
        self.assertEqual(bad["fault"]["predicate"], "advanced")
        self.assertEqual(bad["fault"]["arguments"], [0, 0])
        self.witness(STEP.replace("x < max_int", "x <= max_int"), "overflow")

    def test_discarded(self):
        text = """let positive x = x > 0
let keep (x : int) = x [@@vox.requires positive]
let f x = let _ = keep x in true
"""
        bad = self.witness(text, "precondition")
        self.assertEqual(bad["observed"], dict(value=True))
        self.assertEqual(bad["inputs"], [0])

    def test_result_type_is_new(self):
        code = self.code("""let allowed x = x < max_int
let empty (x : int) = None [@@vox.requires allowed]
let reset x = if allowed x then empty x else None
""")
        self.assertIn("Contract.given (allowed ", code)
        self.assertIn("Contract.require (allowed ", code)
        self.assertNotIn("allowed {A₀", code)
        self.assertIn("empty {A₀", code)

    def test_signature(self):
        module = self.module(READ, SIGNATURE)
        self.assertIn("Contract.given (valid", module.goal("read")["goal"])
        marker = module.contracts["read"]["requires"]
        self.assertEqual(marker["uid"], module.functions["valid"][0]["uid"])
        self.assertEqual(marker["file"], "user_input.mli")
        self.assertIn("Contract.require", module.prove(None, derive.Budget(20))["Code.antt"].decode())

    def test_signature_must_export_predicate(self):
        with self.assertRaisesRegex(Issue, "Export the predicate"):
            self.code(READ, SIGNATURE.split("\n", 1)[1])

    def test_signature_cannot_hide_precondition(self):
        with self.assertRaisesRegex(Issue, "declare the same"):
            self.code(READ.replace("xs i\nlet find", "xs i [@@vox.requires valid]\nlet find"),
                      SIGNATURE.replace(" [@@vox.requires valid]", ""))

    def test_no_silent_pure_fallback(self):
        text = """let active (b : bool) = b
let must (b : bool) = b [@@vox.check] [@@vox.requires active]
"""
        code = self.code(text)
        self.assertIn("Machine.split", code)
        self.assertIn("Contract.given", code)
        body = self.inspect(text)
        self.assertTrue(machine_types.uses(body))
        with self.assertRaisesRegex(Issue, "safety obligations"):
            lower.render(self.file.name, body)

    def test_option_and_result(self):
        program = """let full = function None -> false | Some _ -> true
let keeps (x : int) y =
  match y with Some z -> x = z | None -> false
let wrap (x : int) = Some x [@@vox.ensures keeps]
let ok x = full (wrap x) [@@vox.check]
let positive = function None -> false | Some x -> x > 0
let get = function Some x -> x - 1 | None -> 0 [@@vox.requires positive]
"""
        code = self.code(program)
        self.assertIn("Contract.returns", code)
        self.assertIn("Choice.valid", code)

    def test_conditions_can_require_linear_reasoning(self):
        text = """let room x = x <= max_int - 2
let after x y = y = (x + 2 [@vox.wrap])
let step x = x + 2 [@@vox.requires room] [@@vox.ensures after]
"""
        code = self.code(text)
        self.assertIn("Linear.", code)
        self.assertIn("Contract.returns", code)

    def test_contract_errors(self):
        for source, why in [
            ("let x i = i + 1 [@@vox.requires well]", "earlier"),
            ("let g x = x > 0\nlet f x = x > 1 [@@vox.ensures g]", "followed by the result"),
            ("let g x = x > 0\nlet f x = not x [@@vox.requires g]", "same arguments"),
            ("let g x = x + 0\nlet f x = x > 0 [@@vox.requires g]", "Boolean"),
            ("let g x = x > 0\nlet f x = x > 0 [@@vox.check] [@@vox.ensures g]", "one result"),
            ("let g (x : int) = true\nlet f x = x > 0 [@@vox.requires g]\n"
             "let z x = x + 1 [@@vox.requires f]", "unconditional"),
        ]:
            with self.subTest(source=source), self.assertRaisesRegex(Issue, why) as failure:
                self.code(source)
            self.assertEqual(failure.exception.code, "V301")

    def test_marker_errors(self):
        for marker in ("requires", "ensures"):
            attr = f"[@@vox.{marker} g]"
            for bad in (attr + attr, f"[@@vox.{marker}]", f"[@@vox.{marker} Foo.g]",
                        f"[@@vox.{marker} (g x)]", f"[@@vox.{marker} true]"):
                with self.subTest(marker=bad), self.assertRaises(Issue) as failure:
                    self.inspect("let f x = x " + bad)
                self.assertEqual(failure.exception.code, "V201")


if __name__ == "__main__":
    unittest.main()
