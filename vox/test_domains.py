"""Every reached restriction is an obligation, even when the answer is discarded."""
import unittest

import data_example
from diagnostics import Issue
import module_api
import module_project
from test_programs import Capture


FIRST = """let ready = function [] -> false | _ :: _ -> true
let supplied (xs : 'a list) = function None -> false | Some (_ : 'a) -> ready xs
let first = function [] -> None | x :: _ -> Some x
[@@vox.requires ready] [@@vox.ensures supplied]
"""


class Calls(Capture):
    def compile(self, code):
        report = dict(declarations=self.inspect(FIRST + code))
        return module_project.Project(self.file), report

    def view(self, code):
        project, report = self.compile(code)
        return project.preview(report, 128)

    def test_result(self):
        model = self.view("")
        self.assertEqual(model["automatic"], {"Code.contract_first": "first"})
        self.assertIn("cond (ready {A₀ = A₀} p₀) (supplied", model["goals"]["first"]["goal"])
        self.assertNotIn("callSites", model)

    def test_unused(self):
        project, report = self.compile("let drop xs = let _ = first xs in false")
        model = project.preview(report, 4)
        self.assertEqual(model["automatic"]["Code.calls_drop"], "drop")
        site, = model["callSites"]["drop"]
        self.assertEqual((site["name"], site["requires"]), ("first", "ready"))
        self.assertIn("admit₀drop {A₀ = A₀} x₀ = (ready {A₀ = A₀} x₀)", model["code"])
        written = project.preview(report, 0, goals_only=True)
        self.assertIn("admit₀drop", written["goals"]["drop"]["goal"])
        self.assertEqual(project.proof({}, report, 4).fields("")["callSites"], model["callSites"])

    def test_short_circuit(self):
        model = self.view("""let all xs = ready xs && supplied xs (first xs)
let any xs = not (ready xs) || supplied xs (first xs)
let guarded xs = if ready xs then first xs else None
let skip xs = if ready xs then None else first xs
""")
        gates = [s for s in model["code"].splitlines() if s.startswith("admit₀")]
        self.assertEqual(len(gates), 4)
        self.assertTrue(gates[0].endswith("(ready {A₀ = A₀} x₀) true)"))
        self.assertTrue(gates[1].endswith("true (ready {A₀ = A₀} x₀))"))
        self.assertEqual(gates[0].split(" = (cond ")[1], gates[2].split(" = (cond ")[1])
        self.assertTrue(gates[3].endswith("true (ready {A₀ = A₀} x₀))"))

    def test_match(self):
        model = self.view("""let keep xs = let same = xs in
  match same with [] -> None | _ :: _ -> first same
let test xs =
  match first xs with None -> false | Some _ -> true
""")
        self.assertIn("(let x₁ : (List A₀) = x₀ in (elim x₁", model["code"])
        self.assertIn("admit₀test {A₀ = A₀} x₀ = (ready", model["code"])

    def test_fields(self):
        model = self.view("""type 'a packet = { a : 'a option; b : 'a option }
let pack x y = { b = first y; a = first x }
let save x y = { (pack x y) with b = first y }
let both x y = Some (first x, first y)
""")
        self.assertEqual({k: len(v) for k, v in model["callSites"].items()},
                         {"pack": 2, "save": 1, "both": 2})
        self.assertEqual(model["code"].count("◌&&◌ (ready"), 2)

    def test_recursive(self):
        model = self.view("""let rec last = function
  | [] -> None
  | _ :: xs -> last xs
[@@vox.requires ready]""")
        site, = model["callSites"]["last"]
        self.assertEqual(site["name"], "last")
        self.assertIn("cond (ready", model["goals"]["last"]["goal"])
        goal = model["goals"]["last"]["goal"]
        self.assertIn("ready {A₀ = A₀} p₀", goal)
        self.assertIn("admit₀last {A₀ = A₀} {A₁ = A₁} p₀", goal)

    def test_output_variable(self):
        model = self.view("""let empty xs = let _ = first xs in None [@@vox.requires ready]""")
        goal = model["goals"]["empty"]["goal"]
        self.assertIn("ready {A₀ = A₀} p₀", goal)
        self.assertIn("admit₀empty {A₀ = A₀} {A₁ = A₁} p₀", goal)

    def test_callback(self):
        call = "let run f x = f x\n"
        for expr in ("first", "(fun ys -> first ys)", "(function ys -> first ys)"):
            with self.subTest(expr=expr), self.assertRaisesRegex(Issue, "helper"):
                self.view(call + "let bad xs = run " + expr + " xs")
        model = self.view(call + """let peek xs = if ready xs then first xs else None
let good xs = run peek xs""")
        self.assertEqual(list(model["callSites"]), ["peek"])

    def test_public_probe(self):
        _, report = self.compile("""let unguarded ignored xs = let _ = first xs in ignored
let guarded xs = if ready xs then first xs else None
let covered xs = let _ = first xs in true [@@vox.requires ready]""")
        body = module_api.declarations("example.ml", report)
        names = {d["name"] for d in body}
        call, = data_example.observations("M", body[-3], ("true", "[]"), names)
        self.assertEqual(call[0], "(let _ = M.unguarded true [] in M.ready [])")
        self.assertEqual(call[1]["callee"], "first")
        self.assertFalse(list(data_example.observations("M", body[-2], ("[]",), names)))
        self.assertFalse(list(data_example.observations("M", body[-3], ("true", "[]"), set())))
        probe, = data_example.observations("M", body[-1], ("[]",), names)
        self.assertTrue(probe[0].startswith("not (M.ready []) || "))


if __name__ == "__main__":
    unittest.main()
