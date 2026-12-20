"""Exercise the reusable reader independently of the Guide's two applications."""
from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from capture import OUT
import diagnostics
import lower
import user_program


class Translation(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="vox-sample-")
        self.addCleanup(directory.cleanup)
        self.work = Path(directory.name)
        self.file = self.work / "user_input.ml"

    def inspect(self, source, *, replaced=None):
        self.file.write_text(source)
        subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", self.file.name],
                       cwd=self.work, capture_output=True, check=True)
        if replaced is not None:
            self.file.write_text(replaced)
        reader = (OUT / "native/vox/inspect.exe").resolve()
        run = subprocess.run([reader, "module", self.file, self.file.with_suffix(".cmt")],
                             cwd=self.work, text=True, capture_output=True)
        if run.returncode:
            raise diagnostics.unsupported(self.file.name, run.stderr)
        return json.loads(run.stdout)["declarations"]

    def model(self, source):
        return lower.render(self.file.name, self.inspect(source)).decode()

    def test_stale_cmt(self):
        with self.assertRaisesRegex(diagnostics.Issue, "stale or mismatched source"):
            self.inspect("let flip = fun a -> not a", replaced="let flip a = a")

    def test_shadowing(self):
        data = self.inspect("let apply x y = let x = not y in x || y")
        body = data[0]["body"]
        self.assertEqual(body["pattern"]["slot"], body["body"]["args"][0]["slot"])
        self.assertNotEqual(data[0]["params"][0]["slot"], body["pattern"]["slot"])
        broken = deepcopy(data)
        broken[0]["body"]["body"]["args"][0]["slot"] = 93
        with self.assertRaisesRegex(diagnostics.Issue, "unbound"):
            lower.render("user_input.ml", broken)

    def test_recursive_identity(self):
        code = self.model("""type 'a chain = End of 'a | More of 'a chain
let rec item c = match c with End x -> x | More next -> item next
let pick default = function None -> default | Some c -> item c
""")
        self.assertIn("(chain A₀) → A₀", code)
        self.assertIn("pick x₀ (some x₁) = (item x₁)", code)
        with self.assertRaisesRegex(diagnostics.Issue, "strict part"):
            self.model("let rec f xs = match xs with [] -> false | _ :: rest -> f xs")

    def test_check_count(self):
        data = self.inspect("""type port = Ground | Left | Right
let self (p : port) = p = p [@@vox.check]
let stable a b = (a && b) = (b && a) [@@vox.check]""")
        text = lower.render("arbitrary.ml", data, 7).decode()
        self.assertEqual(text.count(" = refl"), 7)
        self.assertIn("equal₀port Ground Ground = true", text)
        self.assertIn("equal₀bool false false = true", text)
        with self.assertRaisesRegex(diagnostics.Issue, "4 cases with 3 remaining"):
            lower.render("arbitrary.ml", data, 6)

    def test_pure_boundary(self):
        for program in [
            "let f a = if a then true else failwith \"missing\"",
            "let f a = let _ = print_endline \"trace\" in not a",
            "let f = function Some b -> not b",
            "let f = function Some b when b -> true | _ -> false",
            "let f a = (not a [@vox.check])",
            "let f a = let b = not a [@@vox.check] in b",
            "let f a = not a [@@vox.check true]",
            "let f a = not a [@@vox.check] [@@vox.check]",
            "let f a = not a [@@vox.check]\nlet g a = not a [@@vox.typo]",
            "let f a = not a\nlet f a = a",
            "let (&&) a b = a\nlet decide a b = a && b",
            "let f a = a + 1",
            "let f a = Some a = None",
            "let f a = match a with None -> false | Some _ -> true [@@vox.check]",
            "type a = X of bool\nlet f x = x = X true",
            "let f a = Stdlib.Sys.opaque_identity (not a)",
            "let f a = Obj.magic a",
            "let g a = not a\nlet f (a : bool) = g",
        ]:
            with self.subTest(program=program), self.assertRaises(diagnostics.Issue):
                self.model(program)

    def test_connection(self):
        targets = {"law_foo": "foo"}
        path = '"std.Path.◌≡◌" {0} T '
        call = '"vox.Code.foo"'
        statement = path + call + " y"
        user_program.audit(targets, {"law_foo": "(arg : (T → T)) → " + statement})
        for bad in (path + "x x", statement + " → " + path + "x x", call, path + '"vox.Code.foobar" x'):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                user_program.audit(targets, {"law_foo": bad})


if __name__ == "__main__":
    unittest.main()
