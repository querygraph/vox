"""Exercise machine contracts over typed native input."""
from pathlib import Path
import subprocess
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import derive
import diagnostics
import machine
import module_project
import module_feedback
from test_programs import Capture


class Machine(Capture):
    def machine(self, source):
        ds = self.inspect(source)
        return machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), ds)

    def test_assertions_are_obligations(self):
        source = """let checked n =
  if n < 0 then 0 else (
    assert (n >= 0);
    assert (n < 1 || n >= 1);
    if n >= 0 then n else assert false)"""
        module = self.machine(source)
        model = module.model()
        self.assertEqual([site[0][0] for site in model["assertions"]["checked"]], [3, 4, 5])
        code = module.prove(None, derive.Budget(64))["Code.antt"].decode()
        self.assertEqual(code.count("Contract.require"), 2)
        self.assertIn("Contract.stop", code)
        self.assertIn("Code/Contract.antt", model["support"])

    def test_assertion_never_supplies_a_free_fact(self):
        for source, kind in [
            ("let f b = assert b; not b", "assertion"),
            ("let f x = if x < 0 then x else assert false", "assertion"),
            ("let f a i = assert (0 <= i && i < Iarray.length a); Iarray.get a i + 0", "assertion"),
            ("let f n = assert (n + 1 > n); n", "overflow"),
            ("let f a = assert (Iarray.get a 0 = 0); 0", "bounds"),
            ("let f n = let _ = (assert (n > 0); n) in true", "assertion"),
            ("let f n = assert (n >= 0 || n < 0); n + 1", "overflow"),
        ]:
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue) as error:
                self.machine(source).prove(None, derive.Budget(128))
            self.assertEqual(error.exception.code, "V110")
            self.assertEqual(error.exception.detail["fault"]["kind"], kind)

    def test_assert_the_actual_answer(self):
        m = self.machine("""let complement n =
  let x = if n < 0 then 0 else if n > 100 then 100 else n in
  let y = 100 - x in
  assert (0 <= y && y <= 100);
  assert (y = 100 - x);
  y""")
        m.prove(None, derive.Budget(64))

    def test_assertion_dead_operand(self):
        source = """let f a =
  assert (Iarray.length a = 0 || Iarray.get a 0 >= min_int);
  Iarray.length a"""
        self.machine(source).prove(None, derive.Budget(64))

    def test_bounded_integer_helpers(self):
        m = self.machine("""let positive (n : Int.t) = max 0 n
let bounded n = Int.min 100 (positive n)
let next n = if n < max_int then Int.succ n else n
let previous n = if n > Int.min_int then pred n else n
let distance n = if n = min_int then None else Some (Int.abs n)
let valid n = let x = bounded n in 0 <= x && x <= 100 [@@vox.check]""")
        code = m.prove(None, derive.Budget(256))["Code.antt"].decode()
        for name in ("Machine.bind", "Machine.choose", "Machine.inc", "Machine.dec"):
            self.assertIn(name, code)

    def test_helper_boundaries_and_strict_arguments(self):
        for source, expected in [
            ("x = abs x", -(2**30)),
            ("x = Int.abs x", -(2**30)),
            ("x = max Int.max_int (Int.succ x)", 2**30 - 1),
            ("x = Int.min Int.min_int (succ x)", 2**30 - 1),
            ("x = min (Int.pred x) min_int", -(2**30)),
            ("x = Int.max (pred x) max_int", -(2**30))]:
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue) as error:
                self.machine("let f " + source).prove(None, derive.Budget(128))
            self.assertEqual(error.exception.code, "V110")
            self.assertEqual(error.exception.detail["inputs"], [expected])
            self.assertEqual(error.exception.detail["fault"]["kind"], "overflow")

    def test_integer_call_identities(self):
        # Match the callee by compiler identity and keep its generated
        # binders distinct from the caller's variables.
        self.machine("""let correct left right value =
  let _ = max left (min value right) in
  let _ = Int.abs (max 0 value) in
  left = left && right = right [@@vox.check]""").prove(None, derive.Budget(100))
        source = """let max x y = x
let prop n = max n 0 >= 0 [@@vox.check]"""
        with self.assertRaises(diagnostics.Issue) as error:
            self.machine(source).prove(None, derive.Budget(64))
        self.assertEqual(error.exception.code, "V110")
        self.assertLess(error.exception.detail["inputs"][0], 0)

    def test_helper_evaluates_argument_once(self):
        code = self.machine("let f a = Int.min (Iarray.get a 0) max_int").model()["code"]
        self.assertEqual(code.count("Machine.read"), 1)
        body = "let f a = min min_int (Iarray.get a 0)"
        with self.assertRaises(diagnostics.Issue) as error:
            self.machine(body).prove(None, derive.Budget(40))
        self.assertEqual(error.exception.detail["fault"]["kind"], "bounds")

    def test_reuse_is_a_checked_application(self):
        module = self.machine("""let up n = if n < 100 then succ n else n
let step n = up n""")
        proof = module.prove(None, derive.Budget(64))["Code.antt"].decode()
        tail = proof.split("pub safe_step :", 1)[1]
        self.assertIn("(safe_up lo₀ hi₀ ", tail)
        # Omitting an automatic proof leaves no in-scope name.
        alone = module.prove(None, derive.Budget(64), {"Code.safe_step": "step"})
        self.assertNotIn(b"safe_up", alone["Code.antt"])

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
            "let f x y = x * y",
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
            "let f i = Int.lognot i",
            "let f b = min b true",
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

    def test_same_index(self):
        source = """let stable a =
  Iarray.length a = 0 || Iarray.get a 0 = (Iarray.get a 0 : int)
[@@vox.check]

let congruent (a : int iarray) i j =
  if i >= 0 && i < Iarray.length a && j >= 0 && j < Iarray.length a then
    let first = Iarray.get a i in
    let second = Iarray.get a j in
    i <> j || first = second
  else true
[@@vox.check]

let tags (a : bool iarray) i j =
  if i >= 0 && i < Iarray.length a && j >= 0 && j < Iarray.length a then
    let first = Iarray.get a i in
    let second = Iarray.get a j in
    i <> j || first = second
  else true
[@@vox.check]

let later (a : bool iarray) i j =
  if i >= 0 && i < Iarray.length a && j >= 0 && j < Iarray.length a then
    let first = Iarray.get a i in
    let second = Iarray.get a j in
    first = second || i <> j
  else true
[@@vox.check]

let nest (a : int iarray) i =
  if i >= 0 && i < Iarray.length a then
    let j = Iarray.get a i in
    if j >= 0 && j < Iarray.length a then
      let k = Iarray.get a i in
      Iarray.get a j = Iarray.get a k
    else true
  else true
[@@vox.check]"""
        module = self.machine(source)
        terms = module.prove(None, derive.Budget(500))["Code.antt"]
        for proof in (b"sameCell", b"transportBit", b"conflict"):
            self.assertIn(b"Machine." + proof, terms)
        # Distinct buffers with the same index may hold different data.
        with self.assertRaises(diagnostics.Issue) as error:
            self.machine("""let f a b =
  Iarray.length a = 0 || Iarray.length b = 0 ||
  Iarray.get a 0 = (Iarray.get b 0 : bool) [@@vox.check]""").prove(None, derive.Budget(100))
        self.assertEqual(error.exception.code, "V110")
        a, b = error.exception.detail["inputs"]
        self.assertNotEqual(a["cells"], b["cells"])

    def test_limit_facts(self):
        source = """let before_max a = Iarray.length a < max_int [@@vox.check]
let one_more a = Iarray.length a + 1
let two_more a = Iarray.length a + 1 + 1
let below_zero a = Iarray.length a - 1 - 1 - 1
let pos i = if i < 0 then 0 else 1 + 1 + 1
let end_is_safe a = two_more a > Iarray.length a [@@vox.check]"""
        m = self.machine(source)
        code = m.prove(None, derive.Budget(100))["Code.antt"].decode()
        self.assertIn("Machine.Le (suc_ℤ cap₀) hi₀", code)
        # A hypothetical target can have no headroom. Inspect a
        # sparse witness without allocating the array.
        target = dict(intBits=31, arrayLimit=2**30 - 1)
        ds = self.inspect("let f a = Iarray.length a + 1")
        with self.assertRaises(diagnostics.Issue) as error:
            machine.Module(self.file.name, target, ds).prove(None, derive.Budget(20))
        self.assertEqual(error.exception.code, "V110")
        self.assertEqual(error.exception.detail["inputs"][0]["length"], 2**30 - 1)

    def test_unwitnessed_goal(self):
        # Both cells are true on the disputed path. The solver
        # does not yet split an unknown index into {0,1}.
        with self.assertRaises(diagnostics.Issue) as error:
            self.machine("""let f a i =
  if Iarray.length a - 1 = 1 && 0 <= i && i < Iarray.length a then
    not (Iarray.get a 0 && Iarray.get a 1) || Iarray.get a i
  else true
[@@vox.check]""").prove(None, derive.Budget(100))
        self.assertEqual(error.exception.code, "V302")
        self.assertNotIn("inputs", error.exception.detail)

    def test_support_failure_precedes_a_dependent_goal(self):
        module = "Code/Parallel.antt"
        modules = {module: b"", "Lib.antt": b""}
        log = self.work / "log"
        start = "----- Vox elaboration -----\n"
        broken = ("src/Code/Parallel.antt:828:1: note: public declaration\n"
                  "src/Code/Parallel.antt:830:5: Scope: private type in observe\n"
                  "src/Code.antt:21:1: DependsOnUnadmitted: goal rejected\n"
                  "src/Lib.antt:2:1: DependsOnUnadmitted: proof rejected\n")

        def issue(text):
            log.write_text(text)
            return module_feedback.support_error("rows.ml", modules, self.work)

        failed = issue(start + broken)
        self.assertEqual((failed.path, failed.category, failed.code), ("rows.ml", "tool", "V501"))
        self.assertIn("Scope: private type", failed.message)
        self.assertEqual(failed.detail["generated"], dict(path=module, line=830, column=5))
        self.assertIsNone(issue(broken))
        self.assertIsNone(issue(start + "----- Vox elaborated -----\n" + broken))
        self.assertIsNone(issue(start + "src/Lib.antt:2:1: TypeMismatch: wrong proof\n"))
        self.assertIsNone(issue(start + "src/Code/Other.antt:2:1: Parse: unknown\n"))
        self.assertIsNone(issue(start + "src/Code/Parallel.antt:3:1: DependsOnUnadmitted: skipped\n"))

    def test_hole_locations(self):
        # The compiler emits byte columns and AnTT counts characters.
        # Its progress reports on stderr can arrive inside a goal if
        # a transport combines the two streams.
        source = "mod Code\nproof_f α = ?\nproof_g β = ?\n"
        output = ("src/Lib.antt:2:13: goal ? in `proof_f`\n"
                  "    α : Bool\n  ⊢ true ≡ true\n"
                  "src/Lib.antt:3:13: goal ? in `proof_g`\n"
                  "    β : Bool\n  ⊢ false ≡ false\n")
        totals = "src/Lib.antt: 2 with holes (2 holes)\n"

        def run(*args, **kwargs):
            self.assertTrue(kwargs.get("capture_output"))
            return subprocess.CompletedProcess(args, 1, output.encode(), totals.encode())

        with patch("replay.antt_tools", return_value=(None, [], "antt", None)), \
             patch("replay.bundle", return_value=(b"", None)), \
             patch("subprocess.run", side_effect=run):
            issues = list(module_feedback.holes({"Lib.antt": source.encode()},
                                                {"Lib.antt": ("demo.antt", 1)}, 1))
        self.assertEqual([i.span[0] for i in issues], [[1, 13], [2, 13]])
        self.assertIn("⊢ true ≡ true", issues[0].detail["goal"])
        self.assertIn("⊢ false ≡ false", issues[1].detail["goal"])
        self.assertNotIn("proof_g", issues[0].detail["goal"])
        self.assertNotIn("holes", issues[1].detail["goal"])

    def test_companions_of_a_linked_caller(self):
        module = SimpleNamespace(file=Path("fan.ml"), provider=Path("wire.ml"))
        linked = {name: b"mod Code\n" for name in ("Lib.antt", "Client.antt", "Link.antt", "Link/Provider.antt")}
        library = {"Link/Provider.antt": ("wire.antt", 1)}
        # The library can have a hole even when its caller has no laws.
        self.assertEqual(module_feedback.companions(module, linked), library)
        self.assertEqual(module_feedback.companions(module, {**linked, "Proof.antt": b""}),
                         {"Proof.antt": ("fan.antt", 0), **library})

    def test_manual_proof(self):
        report = dict(intBits=63, arrayLimit=100, declarations=self.inspect(
            "let keep x (i : int) = x\nlet advance i = if i < max_int then i + 1 else i"))
        project = module_project.Project(self.file)
        model = project.preview(report, 20)
        goal = model["goals"]["keep"]
        self.assertIn("Goal_keep : Type 1", goal["goal"])
        self.assertIn("proof_keep A₀ lo₀ hi₀", goal["template"])
        files = {"source/user_input.antt": goal["template"].encode()}
        package = project.proof(files, report, 20)
        self.assertEqual(package.targets, {"proof_keep": "keep", "Code.safe_advance": "advance"})
        self.assertIn(goal["goal"].encode(), package.files["Code.antt"])
        self.assertNotIn(b"pub safe_keep", package.files["Code.antt"])
        m = package.arithmetic
        statement = machine.Goal(m.functions["advance"][0], m.target).expected
        expected = '"vox.Code.Goal_keep"'
        package.audit({"proof_keep": expected, "Code.safe_advance": statement})
        for bad in ["Unit → " + expected, expected + " → " + expected, '"vox.Code.Goal_advance"']:
            with self.assertRaisesRegex(ValueError, "exactly"):
                package.audit({"proof_keep": bad, "Code.safe_advance": statement})
        with self.assertRaisesRegex(ValueError, "exactly one"):
            m.audit({"Code.safe_advance": "advance"}, {})
        for bad in [b"proof_ghost : Code.Goal_keep", files["source/user_input.antt"] * 2]:
            with self.assertRaises(diagnostics.Issue):
                project.proof({"source/user_input.antt": bad}, report, 20)

    def test_machine_audit(self):
        m = self.machine("let move i = if i > min_int then i - 1 else i")
        check = "Code.safe_move"
        good = machine.Goal(m.functions["move"][0], m.target).expected
        m.audit(m.automatic, {check:good})
        for bad in (good.replace("Fits", "Le"), good.replace("move", "moved"), good + " → T"):
            with self.assertRaisesRegex(ValueError, "predicate"):
                m.audit(m.automatic, {check:bad})
        with self.assertRaisesRegex(ValueError, "postcondition"):
            m.audit({**m.automatic, "law_move": "move"}, {check: good, "law_move": good + " → T"})

    def test_target(self):
        for target in [dict(intBits=0, arrayLimit=1), dict(intBits=63, arrayLimit=-1),
                       dict(intBits=31, arrayLimit=1 << 30), dict(intBits=True, arrayLimit=1),
                       dict(intBits=31, arrayLimit=20, signature=dict(intBits=63, arrayLimit=20))]:
            with self.subTest(target=target), self.assertRaises(ValueError):
                machine.target(target)


if __name__ == "__main__":
    unittest.main()
