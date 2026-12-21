"""A failing guard resumes with the next arm, including in a domain check."""
import unittest

from diagnostics import Issue
import derive
import lower
import machine
import module_project
from test_programs import Capture


LOCK = """let entitled (b : bool) = b
let occupied b = not b [@@vox.requires entitled]
"""


class Guards(Capture):
    def view(self, source):
        report = dict(declarations=self.inspect(LOCK + source))
        return module_project.Project(self.file).preview(report, 32)

    def test_slot_and_shadowing(self):
        decls = self.inspect("""let run x = function
  | Some x when x -> not x
  | _ -> x""")
        arg, = decls[0]["params"]
        first, plain = decls[0]["cases"]
        slot = first["pattern"]["args"][0]["slot"]
        self.assertEqual(first["guard"]["slot"], slot)
        self.assertEqual(first["body"]["args"][0]["slot"], slot)
        self.assertEqual(plain["body"]["slot"], arg["slot"])
        self.assertNotEqual(slot, arg["slot"])
        text = lower.render(self.file.name, decls).decode()
        self.assertIn("(cond x₁ (not x₁) plain₀)", text)
        self.assertNotIn("Subject₀", text)
        first["guard"]["slot"] = 42
        with self.assertRaisesRegex(Issue, "unbound"):
            lower.render(self.file.name, decls)

    def test_first_matching_alternative(self):
        code = self.model("""let pick x = match (Some x, Some (not x)) with
  | Some b, _ | _, Some b when b -> true
  | _ -> false""")
        self.assertEqual(code.count("pub data Subject₀"), 1)
        self.assertEqual(code.count("((some x₀), (some (not x₀)))"), 1)
        self.assertEqual(code.count("(cond x₁ true plain₀)"), 1)
        self.assertEqual(code.count("(arm₀ x₁)"), 2)
        self.assertIn("| _ ↦ plain₀", code)

    def test_check_a_reached_guard_before_taking_either_exit(self):
        view = self.view("""let answer = function
  | false -> false
  | b when occupied b -> false
  | _ -> true""")
        call, = view["callSites"]["answer"]
        self.assertEqual((call["name"], call["requires"]), ("occupied", "entitled"))
        self.assertEqual(view["automatic"]["Code.calls_answer"], "answer")
        self.assertIn("(cond (entitled x₀) (cond (occupied x₀) true plain₀) false)", view["code"])
        self.assertIn("[ false ↦ plain₀ | _ ↦ next₁ ]", view["code"])

    def test_call_in_the_selected_body(self):
        model = self.view("""let enter = function
  | Some b when b -> occupied b
  | _ -> false""")
        self.assertIn("(cond x₀ (entitled x₀) plain₀)", model["code"])
        self.assertEqual(len(model["callSites"]["enter"]), 1)

    def test_nested_guard_growth(self):
        expr = "occupied x"
        for _ in range(12):
            expr = f"(match x with _ when {expr} -> true | _ -> false)"
        text = self.view("let check x = " + expr)["code"]
        self.assertLess(len(text), 25000)
        self.assertEqual(text.count("(entitled x₀)"), 1)

    def test_finite_guard_fields(self):
        rows = self.inspect("""type task = Local of bool * bool | Foreign of bool * bool
let ready = function
  | Local (x, _) | Foreign (_, x) when x -> true
  | _ -> false
let ticket t = ready t || not (ready t) [@@vox.check]""")
        text = lower.render(self.file.name, rows, 4).decode()
        self.assertIn("check_ticket (Local false v₀x₁)", text)
        self.assertIn("check_ticket (Foreign v₀x₀ true)", text)
        self.assertEqual(text.count("check_ticket ("), 4)
        with self.assertRaises(Issue) as failure:
            lower.render(self.file.name, rows, 3)
        self.assertEqual(failure.exception.code, "V402")

    def test_callback(self):
        body = """let pass f b = f b
let choose b = pass (function x when x -> true | _ -> false) b"""
        self.assertIn("(cond x₁ true plain₀)", self.model(body))
        with self.assertRaisesRegex(Issue, "checked domain"):
            self.view(body.replace("when x", "when occupied x"))

    def test_recursion(self):
        body = """let rec every = function
  | [] -> true
  | x :: xs -> match x with b when b -> every xs | _ -> false"""
        self.assertIn("(every x₁)", self.model(body))
        with self.assertRaisesRegex(Issue, "unguarded outer match"):
            self.model("let rec every = function [] -> true | x :: xs when x -> every xs | _ -> false")
        with self.assertRaisesRegex(Issue, "strict part"):
            self.model(body.replace("when b", "when every (b :: xs)"))

    def test_exhaustive(self):
        with self.assertRaises(Issue):
            self.inspect("let read = function Some b when b -> true | None -> false")
        decls = self.inspect("let read = function b when b -> true | _ -> false")
        decls[0]["cases"].pop()
        with self.assertRaisesRegex(Issue, "exhaustive"):
            lower.render(self.file.name, decls)

    def test_machine_match_fails_closed(self):
        decls = self.inspect("""let read = function
  | Some i when i = max_int -> i
  | Some i -> i + 1
  | None -> 0""")
        with self.assertRaisesRegex(Issue, "machine option match"):
            mod = machine.Module(self.file.name, dict(intBits=31, arrayLimit=4000), decls)
            mod.prove(None, derive.Budget(32))


if __name__ == "__main__":
    unittest.main()
