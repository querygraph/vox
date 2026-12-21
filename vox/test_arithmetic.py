"""Arithmetic over compiled operations, larger literals and live edits."""
import itertools
import random
import unittest

import derive
import diagnostics
import machine
import machine_linear
from machine_order import Fact, Term
from machine_types import ZERO
from test_programs import Capture


class Arithmetic(Capture):
    def program(self, source, bits=31):
        return machine.Module(self.file.name, dict(intBits=bits, arrayLimit=4000), self.inspect(source))

    def reject(self, source, expected="V110", bits=31):
        with self.assertRaises(diagnostics.Issue) as error:
            self.program(source, bits).prove(None, derive.Budget(500))
        self.assertEqual(error.exception.code, expected)
        return error.exception.detail

    def test_divide(self):
        source = """let ratio n d = if d > 0 then Some (n / d) else None
let third n = n / 3
let smaller n =
  let x = third n in
  if n < 0 then n <= x && x <= 0 else 0 <= x && x <= n
[@@vox.check]
"""
        for width in (31, 63):
            proof = self.program(source, width).prove(None, derive.Budget(256))
            self.assertIn("Code/Quotient.antt", proof)
            self.assertIn(b"Quotient.fits", proof["Code.antt"])
            self.assertIn(b"check_smaller", proof["Code.antt"])
        plain = self.program("let dec x = if x > 0 then x - 1 else x")
        self.assertNotIn("Code/Quotient.antt", plain.prove(None, derive.Budget(64)))

    def test_zero_divisor(self):
        for body in ("x / y", "let _ = x / y in 0", "if y >= 0 then x / y else 0"):
            fault = self.reject("let f x y = " + body)
            self.assertEqual(fault["fault"]["kind"], "division_by_zero")
            self.assertEqual(fault["inputs"][1], 0)
            self.assertEqual(fault["observed"], dict(exception="Division_by_zero"))
        open_goal = self.reject("let f n = n / -1", "V302")
        self.assertIn("positive divisor", open_goal["goal"])

    def test_quotients_round_toward_zero(self):
        source = "let f n = if n = -7 then n / 3 = -3 else true [@@vox.check]"
        problem = self.reject(source)
        self.assertEqual(problem["inputs"], [-7])
        self.assertEqual(problem["observed"], dict(value=False))

    def test_quotient_keeps_operands_live(self):
        bad = self.reject("let f x = (x + 1) / 3")
        self.assertEqual(bad["fault"]["kind"], "overflow")
        bad = self.reject("let f x = x / (max_int + 1)")
        self.assertEqual(bad["fault"]["kind"], "overflow")
        safe = "let f n d = if d > 0 then (n / d) / d else 0"
        self.program(safe).prove(None, derive.Budget(96))

    def test_operands(self):
        source = """let add x y =
  if y > 0 then if x > max_int - y then max_int else x + y
  else if x < min_int - y then min_int else x + y
let low x y = y < 0 || add x y >= x [@@vox.check]
let symmetry x y = add x y = add y x [@@vox.check]
let minus x y = (x - y [@vox.wrap])
let plus x y = (x + y [@vox.wrap])
let back x y = minus (plus x y) y = x [@@vox.check]
let opposite x = (-x [@vox.wrap])
let undo x = opposite (opposite x) = x [@@vox.check]
let offset x = if 0 <= x && x <= 10 then 500 - x else 0"""
        m = self.program(source)
        self.assertEqual([w["operation"] for w in m.wraps], ["sub", "add", "neg"])
        code = m.prove(None, derive.Budget(500))["Code.antt"].decode()
        for word in ("Machine.add", "Machine.sub", "Machine.wrapAdd", "Machine.wrapSub",
                     "Digits.n500", "Linear.finish", "Digits.positive", "pub check_undo"):
            self.assertIn(word, code)
        self.assertNotIn("axiom", code)

    def test_literals(self):
        source = """let upper (i : int) = i <= 0x3fff_ffff_ffff_ffff [@@vox.check]
let lower (i : int) = i >= -4611686018427387904 [@@vox.check]
let small x = if x <= 0 then 0x3f + x else 40"""
        self.reject(source, "V201")
        large = self.program(source, 63)
        code = large.prove(None, derive.Budget(100))["Code.antt"].decode()
        for name in ("Digits.neg4611686018427387904", "Digits.n4611686018427387903",
                     "lo₀ ≡ Digits.minimum", "hi₀ ≡ Digits.maximum", "Digits.n63"):
            self.assertIn(name, code)
        self.assertNotIn("Machine.Le (suc_ℤ (pos₀ zero₀)) (Machine.plus", code)
        self.assertEqual(self.reject("let bad (_ : bool) = 4 < 3 [@@vox.check]")["fault"]["kind"], "property")

    def test_steps(self):
        for bits in [31, 63]:
            lo = -(2 ** (bits - 1))
            for expr in ("x + y - y", "x - y + y", "if x < 0 then x - 16 else x",
                         "if y = 0 then x else let _ = x + y in 0"):
                with self.subTest(expr=expr, bits=bits):
                    info = self.reject("let f (x : int) (y : int) = " + expr, bits=bits)
                    fault = info["fault"]
                    self.assertEqual(fault["kind"], "overflow")
                    self.assertFalse(lo <= fault["mathematical"] < -lo)
                    self.assertEqual(fault["wrapped"], lo + (fault["mathematical"] - lo) % (1 << bits))
            info = self.reject("let f x = -x", bits=bits)
            self.assertEqual(info["inputs"], [lo])
            self.assertEqual(info["fault"]["operand"], lo)
            self.assertEqual(info["observed"], {"value": lo})

    def test_index(self):
        source = """let get a start len i d =
  let n = Iarray.length a in
  if start >= 0 && start <= n && len <= n - start && i >= 0 && i < len
  then Iarray.get a (start + i) else d"""
        self.program(source).prove(None, derive.Budget(64))
        bad = self.reject(source.replace("i < len", "i <= len"))
        self.assertEqual(bad["fault"]["kind"], "bounds")
        self.assertGreaterEqual(bad["fault"]["index"], bad["fault"]["length"])
        bad = self.reject(source.replace("len <= n - start", "start + len <= n"))
        self.assertEqual(bad["fault"]["kind"], "overflow")
        same = source.replace("Iarray.get a (start + i) else d",
                              "Iarray.get a (start + i) = (Iarray.get a (i + start) : int) else true [@@vox.check]")
        self.program(same).prove(None, derive.Budget(100))

    def test_goal(self):
        original = "let step x = if x < max_int then x + 1 else x"
        extra = """
let f x = if 0 <= x && x <= 1 then x <> 1 - x else true [@@vox.check]
let g x = f x"""
        m = self.program(original + extra)
        self.assertEqual(m.goal("step"), self.program(original).goal("step"))
        self.assertIn("Digits.maximum", m.goal("g")["goal"])
        self.assertIn("Code.Goal_f", m.goal("f")["template"])
        self.reject(original + extra, "V302")

    def test_scale(self):
        for bits in (31, 63):
            program = self.program("""let inside x = -100 <= x && x <= 100
let up x = if inside x then 3 * x else 0
let down x = if inside x then x * (-3) else 0
let expected x = if inside x then up x = x + x + x && up x + down x = 0 else true
[@@vox.check]
let zero x = x * 0 = 0 [@@vox.check]
let unit x = 1 * x = x [@@vox.check]
""", bits)
            code = program.prove(None, derive.Budget(4096))["Code.antt"].decode()
            self.assertIn("check_expected", code)
            self.assertIn("check_unit", code)
            self.assertIn("check_zero", code)
            self.assertIn("Product.Exact Digits.n3", code)
            self.assertIn("Product.Exact m₀ Digits.neg3", code)
            for step in ("start", "add", "double", "negative", "finish", "flip"):
                self.assertIn("Product." + step, code)
            self.assertIn("Code/Product.antt", program.support)

    def test_cancel_large_products(self):
        p = self.program('''let f x =
  not (-10 <= x && x <= 10) || x * 257 + (-257) * x = 0
[@@vox.check]''')
        code = p.prove(None, derive.Budget(4096))["Code.antt"]
        self.assertIn(b"Linear.reduce", code)
        self.assertLess(len(code), 1024 * 1024)

    def test_native_product(self):
        for bits in (31, 63):
            lo = -(2 ** (bits - 1))
            for text in ("5 * x", "x * 7", "x * (-1)", "(-3) * x"):
                failure = self.reject("let product x = " + text, bits=bits)
                fault = failure["fault"]
                self.assertEqual(fault["operator"], "*")
                actual = fault["left"] * fault["right"]
                self.assertEqual(fault["mathematical"], actual)
                self.assertFalse(lo <= actual < -lo)
                self.assertEqual(fault["wrapped"], (actual - lo) % (-2 * lo) + lo)
                self.assertEqual(failure["observed"]["value"], fault["wrapped"])

    def test_scale_evaluates_the_operand(self):
        code = "let f a = 3 * Iarray.get a 0"
        program = self.program(code)
        self.assertEqual(program.code().count("Machine.read"), 1)
        for term in ("0 * Iarray.get a 0", "Iarray.get a 0 * 0"):
            fault = self.reject("let f a = " + term)
            self.assertEqual(fault["fault"]["kind"], "bounds")
        failure = self.reject("let f x = 0 * (x + 1)")
        self.assertEqual(failure["fault"]["operator"], "+")
        self.assertEqual(failure["observed"]["value"], 0)

    def test_scale_is_compact(self):
        for bits in (31, 63):
            for factor in (-(2 ** (bits - 1)), 2 ** (bits - 1) - 1):
                source = f"let f x = ({factor}) * x"
                body = self.program(source, bits).code()
                self.assertLess(len(body), 20000)
                self.assertLess(body.count("Machine.checked"), 2 * bits)
        self.reject("let f x y = x * y", "V201")
        self.reject("let ( * ) a b = a - b\nlet f x = x * 2", "V201")
        self.reject("let f x = (x * 2 [@vox.wrap])", "V201")

    def test_long_carry_chain(self):
        # Every digit of max_int is set. Walking this expansion
        # recursively in the evaluator exhausted the Python stack.
        m = self.program("let f x = if x = 1 then 4611686018427387903 * x else 0", 63)
        code = m.prove(None, derive.Budget(4096))["Code.antt"]
        self.assertIn(b"Product.Exact Digits.n4611686018427387903", code)
        self.assertLess(len(code), 8 * 1024 * 1024)

    def test_bindings(self):
        for seed in (0, 1):
            body = f"let f x = if x = {seed} then " + "let x = x + x in " * 8 + "x else 0"
            proof = self.program(body).prove(None, derive.Budget(4096))["Code.antt"]
            self.assertIn(b"Linear.remember", proof)
            # Inlining all uses generated over 14 MiB at this depth.
            self.assertLess(len(proof), 256 * 1024)
        self.reject("let ( + ) x y = x - y\nlet f x y = x + y", "V201")
        self.reject("let ( ~- ) x = x\nlet f x = -x", "V201")

    def test_multiplier_budget(self):
        f = self.program("let f x = if x = 1 then x + x + x + x + x else 0")
        with self.assertRaisesRegex(diagnostics.Issue, "copies of a bound") as error:
            f.prove(None, derive.Budget(3))
        self.assertEqual(error.exception.code, "V402")
        result = f.prove(None, derive.Budget(100))
        length = sum(t.count(b"\n") for t in result.values())
        self.assertEqual(f.prove(None, derive.Budget(length)), result)


class Feasibility(unittest.TestCase):
    def test_integer_gap(self):
        x = Term("x")
        one = Term(ZERO).shift(1)
        double = x.combine("plus", x)
        facts = [Fact(one, double, "p"), Fact(double, one, "q")]
        self.assertEqual(machine_linear.search(facts, {}, ["x"]), (None, None))

    def test_minimum_replay_size(self):
        # Compare the replay cost with an independent enumeration,
        # counting x twice when it also fixes the result length.
        x, y, z = Term("x"), Term("y"), Term(ZERO)
        points = list(itertools.product(range(5), repeat=2))
        for total, gap, outputs in itertools.product(range(8), range(-3, 4), (0, 1)):
            bounds = [(z, x), (z, y), (x, z.shift(4)), (y, z.shift(4)),
                      (z.shift(total), x.combine("plus", y)), (x, z.shift(2 + gap))]
            facts = [Fact(l, r, str(i)) for i, (l, r) in enumerate(bounds)]
            lengths = ["x", "y"] + ["x"] * outputs
            proof, result = machine_linear.search(facts, {}, ["x", "y"], lengths=lengths)
            valid = [(i, j) for i, j in points if i + j >= total and i <= 2 + gap]
            if not valid:
                self.assertIsNone(result)
                continue
            self.assertIsNone(proof)
            self.assertIsNotNone(result)
            self.assertIn((result["x"], result["y"]), valid)
            self.assertEqual(sum(result[k] for k in lengths),
                             min((1 + outputs) * i + j for i, j in valid))

    def test_fractional_size_does_not_erase_a_witness(self):
        x, y, z = Term("x"), Term("y"), Term(ZERO)
        total = x.combine("plus", y.combine("plus", y))
        facts = [Fact(z.shift(2), total, "a"), Fact(total, z.shift(2), "b"),
                 Fact(z, y, "c"), Fact(z.shift(1), x, "d")]
        # The best rational solution has x=1, y=1/2. Neither
        # integer next to y preserves the equation at that x.
        self.assertEqual(machine_linear.search(facts, {}, ["y", "x"], lengths=["x"]),
                         (None, {"x": 2, "y": 0}))

    def test_combinations(self):
        rng = random.Random(1729)
        names = ["x", "y", "z"]
        xs = list(map(Term, names))
        z = Term(ZERO)
        values = [dict(zip(names, v)) for v in itertools.product(range(-2, 3), repeat=3)]

        def part():
            return rng.choice([*xs, z]).shift(rng.randrange(-2, 3))

        def term():
            return part().combine(rng.choice(("plus", "minus")), part())

        def signed(t, point):
            # Evaluate the original expressions independently.
            if not t.tree:
                return point.get(t.base, 0) + t.offset
            op, a, b = t.tree
            y = signed(b, point)
            return signed(a, point) + (y if op == "plus" else -y) + t.offset

        def gap(f, point):
            return signed(f.left, point) - signed(f.right, point)

        proved = witnessed = 0
        for _ in range(200):
            bounds = [(x, z.shift(2)) for x in xs] + [(z.shift(-2), x) for x in xs]
            bounds.extend((term(), term()) for _ in range(rng.randint(1, 6)))
            fs = [Fact(x, y, str(i)) for i, (x, y) in enumerate(bounds)]
            proof, candidate = machine_linear.search(fs, {}, names)
            if proof:
                self.assertIsNone(candidate)
                self.assertTrue(all(type(n) is int and n > 0 and f in fs for f, n in proof.items()))
                sums = {sum(gap(f, p) * n for f, n in proof.items()) for p in values}
                self.assertEqual(len(sums), 1)
                self.assertGreater(sums.pop(), 0)
                proved += 1
            if candidate:
                self.assertIn(candidate, values)
                self.assertTrue(all(gap(f, candidate) <= 0 for f in fs))
                witnessed += 1
        self.assertGreater(proved, 70)
        self.assertGreater(witnessed, 70)


if __name__ == "__main__":
    unittest.main()
