"""Typed higher-order functions, their callers and the proof boundary."""
from copy import deepcopy
import unittest

import data_example
from diagnostics import Issue
import lower
import module_api
import module_project
from test_programs import Capture


RUN = "let run f x = f x\n"


class Callbacks(Capture):
    def test_polymorphic(self):
        sig = self.inspect("val run : ('a -> 'b) -> 'a -> 'b", interface=True)
        body = self.inspect(RUN)
        self.assertEqual(module_api.shape(sig[0]), module_api.shape(body[0]))
        self.assertEqual(body[0]["inputs"][0], ["arrow", ["param", 0], ["param", 1]])
        self.assertEqual(body[0]["body"]["op"], "apply")
        text = lower.render(self.file.name, body).decode()
        self.assertIn("(A₀ → A₁) → A₀ → A₁", text)
        self.assertIn("x₀ x₁ = (x₀ x₁)", text)

    def test_instantiation(self):
        body = self.inspect(RUN + """let first (x, _) = x
let call a b = run first (a, b)""")
        text = lower.render(self.file.name, body).decode()
        self.assertIn("run {A₀ = (A₀ × A₁)} {A₁ = A₀} (first {A₀ = A₀} {A₁ = A₁})", text)
        bad = deepcopy(body)
        bad[-1]["body"]["args"][0]["type"][2] = ["data", "bool"]
        with self.assertRaisesRegex(Issue, "full type"):
            lower.render(self.file.name, bad)

    def test_scoped(self):
        text = self.model(RUN + """let compose x f g = run (fun x -> g (f x)) x
let replace b x = run (function Some x -> x | None -> b) x
let second x = run (fun (_, b) -> b) x
let flip xs = run not xs""")
        self.assertIn("λ x₃. (x₂ (x₁ x₃))", text)
        self.assertIn("none ↦ x₀", text)
        self.assertIn("elim w", text)
        self.assertIn(" not x₀)", text)

    def test_binding_identity(self):
        rows = self.inspect("let local f x = let f = (fun y -> not (f y)) in f x")
        text = lower.render(self.file.name, rows).decode()
        self.assertIn("λ x₂. (not (x₀ x₂))", text)
        self.assertIn("let x₃ : (A₀ → Bool) =", text)
        self.assertIn("in (x₃ x₁)", text)
        rows[0]["body"]["body"]["slot"] = 2
        with self.assertRaisesRegex(Issue, "unbound"):
            lower.render(self.file.name, rows)

    def test_pair(self):
        text = self.model(RUN + """let swap x = run (fun (a,b) -> b,a) x
let call x = let _,y = swap x in y""")
        self.assertIn("(let (x₁, x₂) : (A₀ × A₁) = w₁ in (x₂, x₁))", text)
        self.assertIn("(let (w₁, x₁) : (A₁ × A₀) = (swap", text)
        with self.assertRaises(Issue):
            self.inspect("let f p = let Some x, _ = p in x")

    def test_subject(self):
        text = self.model("let test f x = match f x with None -> true | Some _ -> false")
        self.assertIn("elim (x₀ x₁)", text)

    def test_assumptions(self):
        report = dict(declarations=self.inspect(RUN + "let agree f g a = (f (g a) : bool) = f (g a) [@@vox.check]"))
        project = module_project.Project(self.file)
        model = project.preview(report, 1)
        public = model["callbacks"]
        self.assertEqual(public["run"], dict(positions=[1], requires=["pure", "total", "deterministic"]))
        self.assertEqual(public["agree"]["positions"], [1, 2])
        self.assertIn("check_agree v₀ v₁ v₂x₀ = refl", model["code"])
        self.assertIn("A₀ → Bool", model["goals"]["agree"]["goal"])
        package = project.proof({}, report, 1)
        self.assertEqual(package.fields("")["callbacks"], public)
        self.assertEqual(module_api.conditions(model), dict(callbacks=public))

    def test_private(self):
        signature = self.inspect("val invert : bool -> bool", interface=True)
        body = self.inspect(RUN + "let invert x = run (fun x -> not x) x")
        report = dict(declarations=body, signature=dict(declarations=signature))
        self.assertNotIn("callbacks", module_project.Project(self.file).preview(report, 1))

    def test_fixtures(self):
        declarations = self.inspect("let ok f (b : bool) = f b [@@vox.check]")
        calls = list(data_example.calls("P", declarations))
        self.assertEqual(len(calls), 8)
        self.assertIn(("(fun x -> not x)", "true"), [args for _, args in calls])

    def test_rejections(self):
        for program in [
            "let f a = run (fun b -> if b then failwith a else true) true",
            "let f a = run (fun b -> incr a; b) true",
            "let f x = run (function Some b -> not b) x",
            "let f x = run (function Some b when failwith b -> true | _ -> false) x",
            "let f x = run (fun b -> Obj.magic b) x",
            "let f (g : bool -> bool -> bool) x = g x x",
            "let f g x = g ~x",
            "let f x = if x then (fun y -> y) else (fun y -> not y)",
            "type t = K of (bool -> bool)\nlet f (K g) = g true",
            "let rec f = function [] -> true | _ :: xs -> run f xs",
            "let rec f g = function [] -> true | _ :: xs -> f g (g xs)",
        ]:
            with self.subTest(program=program), self.assertRaises(Issue):
                self.model(RUN + program)


if __name__ == "__main__":
    unittest.main()
