"""Typed alternatives, ordered cases and aliases in pure OxCaml."""
import unittest

from diagnostics import Issue
import lower
from test_programs import Capture


PARCEL = """type 'a parcel = East of 'a * bool | West of bool * 'a | Empty
"""


class Patterns(Capture):
    def test_position_and_shadowing(self):
        rows = self.inspect(PARCEL + """let address x = function
  | East (x, _) | West (_, x) -> x
  | Empty -> x""")
        d = rows[-1]
        choice, default = d["cases"]
        pat = choice["pattern"]
        self.assertEqual(pat["op"], "or")
        left, right = pat["left"]["args"][0], pat["right"]["args"][1]
        self.assertEqual(left["slot"], right["slot"])
        self.assertEqual(left["slot"], choice["body"]["slot"])
        self.assertNotEqual(left["slot"], default["body"]["slot"])
        code = lower.render(self.file.name, rows).decode()
        self.assertIn("x₀ (East x₁ w₁) = x₁", code)
        self.assertIn("x₀ (West w₁ x₁) = x₁", code)
        self.assertIn("x₀ Empty = x₀", code)
        right["slot"] = 7
        with self.assertRaisesRegex(Issue, "unbound"):
            lower.render(self.file.name, rows)

    def test_order(self):
        code = self.model(PARCEL + """let label = function
  | East (_, true) -> true
  | East (_, _) | West (_, _) -> false
  | Empty -> true""")
        self.assertLess(code.index("(East w₁ true) = true"), code.index("(East w₁ w₂) = false"))
        self.assertLess(code.index("(East w₁ w₂) = false"), code.index("(West w₁ w₂) = false"))

    def test_alias_of_alternatives(self):
        code = self.model(PARCEL + """let keep = function
  | (East (_, true) | West (true, _)) as p -> p
  | _ -> Empty""")
        self.assertIn("(East w₁ true) = (East w₁ true)", code)
        self.assertIn("(West true w₁) = (West true w₁)", code)

    def test_record_alias(self):
        code = self.model("""type 'a row = { flag : bool; item : 'a }
let keep = function
  | { flag = true; _ } as r -> Some r
  | _ -> None""")
        self.assertIn("true w₁) = (some (", code)
        self.assertIn("true w₁))", code)

    def test_product_before_elimination(self):
        source = """type answer = Suppress | Redact | Reveal
let correct within answer =
  match within, answer with
  | true, Reveal -> true
  | false, Suppress -> true
  | _ -> false
"""
        text = self.model(source)
        self.assertIn("Subject₀ (Bool × answer) = pack₀", text)

    def test_nested_bindings(self):
        rows = self.inspect(PARCEL + """let pick d p =
  let packet = Some p in match packet with
  | Some (East (x, b) | West (b, x)) -> if b then x else d
  | Some Empty | None -> d""")
        text = lower.render(self.file.name, rows).decode()
        self.assertEqual(text.count("(cond x₄ x₃ x₀)"), 1)
        self.assertIn("(some (West x₄ x₃)) ↦ (arm₀ x₃ x₄)", text)
        self.assertIn("(some Empty) ↦ arm₁ | none ↦ arm₁", text)
        case = rows[-1]["body"]["body"]["cases"][0]
        case["pattern"]["args"][0]["right"]["args"][0]["slot"] = 9
        with self.assertRaisesRegex(Issue, "alternatives bind different variables"):
            lower.render(self.file.name, rows)

    def test_nesting_shares_the_body(self):
        body = "not x"
        for _ in range(14):
            body = f"(match x with true | false -> {body})"
        text = self.model(f"let keep x = let x = x in {body}")
        self.assertEqual(text.count("(not "), 1)
        self.assertEqual(text.count("let arm"), 14)

    def test_avoid_cross_products(self):
        # These choices are independent. No Cartesian expansion.
        with self.assertRaisesRegex(Issue, "independent groups"):
            self.model("let ok = function (true | false), (true | false) -> true")

    def test_alias_must_be_smaller(self):
        text = self.model("""let rec copy = function
  | [] -> []
  | x :: (_ as rest) -> x :: copy rest""")
        self.assertIn("(copy {A₀ = A₀} w₁)", text)
        with self.assertRaisesRegex(Issue, "strict part"):
            self.model("""let rec spin = function
  | [] -> true
  | (_ :: _) as same -> spin same""")

    def test_split_the_fields_that_are_matched(self):
        rows = self.inspect(PARCEL + """let check = function
  | East (_, true) | West (true, _) -> true
  | _ -> true
let accepted p = check p [@@vox.check]""")
        text = lower.render(self.file.name, rows, 5).decode()
        self.assertEqual(sum(s.startswith("check_accepted ") for s in text.splitlines()), 5)
        with self.assertRaises(Issue) as failure:
            lower.render(self.file.name, rows, 4)
        self.assertEqual(failure.exception.code, "V402")
        simple = self.inspect(PARCEL + """let check = function
  | East (_, _) | West (_, _) | Empty -> true
[@@vox.check]""")
        lower.render(self.file.name, simple, 3)

    def test_unsupported_arms(self):
        for case in ("Some x when print_endline x = () -> true | _ -> false", "Some x -> x"):
            with self.subTest(case=case), self.assertRaises(Issue):
                self.inspect("let read = function " + case)


if __name__ == "__main__":
    unittest.main()
