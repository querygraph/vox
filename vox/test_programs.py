"""Exercise the reusable reader independently of the Guide's two applications."""
from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from capture import OUT
import derive
import diagnostics
import lower
import machine
import module_api
import user_program


class Translation(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="vox-sample-")
        self.addCleanup(directory.cleanup)
        self.work = Path(directory.name)
        self.file = self.work / "user_input.ml"

    def inspect(self, source, *, replaced=None, interface=False):
        file = self.file.with_suffix(".mli") if interface else self.file
        file.write_text(source)
        subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", file.name],
                       cwd=self.work, capture_output=True, check=True)
        if replaced is not None:
            file.write_text(replaced)
        reader = (OUT / "native/vox/inspect.exe").resolve()
        kind, extension = ("module-interface", ".cmti") if interface else ("module", ".cmt")
        run = subprocess.run([reader, kind, file, file.with_suffix(extension)],
                             cwd=self.work, text=True, capture_output=True)
        if run.returncode:
            raise diagnostics.unsupported(file.name, run.stderr)
        return json.loads(run.stdout)["declarations"]

    def model(self, source):
        return lower.render(self.file.name, self.inspect(source)).decode()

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

    def test_stale_cmt(self):
        with self.assertRaisesRegex(diagnostics.Issue, "stale or mismatched source"):
            self.inspect("let flip = fun a -> not a", replaced="let flip a = a")

    def test_stale_cmti(self):
        with self.assertRaisesRegex(diagnostics.Issue, "stale or mismatched source"):
            self.inspect("val flip : bool -> bool", replaced="val flip : bool -> bool [@@vox.law]",
                         interface=True)

    def test_signature(self):
        signature = self.inspect("""type 't bag = Bag of 't
val unpack : 'z bag -> 'z [@@vox.law]
val holds : bool -> bool [@@vox.check]
""", interface=True)
        implementation = self.inspect("""type 'a bag = Bag of 'a
let unpack (Bag a) = a
let hidden x = not x
let holds b = hidden (hidden b) = b [@@vox.check]""")
        report = dict(declarations=implementation, signature=dict(declarations=signature))
        data = module_api.declarations(self.file.name, report)
        rendered = lower.render(self.file.name, data, 2).decode()
        self.assertIn("abbrev hidden ", rendered)
        self.assertIn("abbrev pub unpack ", rendered)
        self.assertEqual(rendered.count(" = refl"), 2)
        self.assertEqual(data[-1]["check_file"], "user_input.mli")
        with self.assertRaisesRegex(diagnostics.Issue, "requires law_unpack"):
            user_program.targets("user_input.antt", None, report)
        with self.assertRaisesRegex(diagnostics.Issue, "exported function hidden"):
            user_program.targets("user_input.antt", b"law_hidden : x", report)
        signature.pop()
        with self.assertRaisesRegex(diagnostics.Issue, "export a property"):
            module_api.declarations(self.file.name, report)

    def test_provider_identities(self):
        # Two operations of the same type. Signature order, rather than
        # order of calls or spelling alone, determines the parameters.
        boolean = ["data", "bool"]
        signature = dict(unit="Wire", digest="crc", interfaces={"Wire": "interface"},
                         declarations=[
                             dict(kind="function", name=x, uid=i, arity=0, inputs=[boolean], output=boolean)
                             for i, x in enumerate(("outer", "unused", "inner"))])
        provider = dict(unit="Wire", signature=signature, compiler="same")
        calls = [dict(op="import", name=name, uid=i, unit="Wire", type=boolean, span=diagnostics.START,
                      args=[dict(type=boolean)]) for name, i in (("inner", 2), ("outer", 0))]
        client = dict(unit="Client", imports={"Wire": "crc"}, interfaces={"Wire": "interface"},
                      compiler="same", declarations=calls)
        used = module_api.operations(self.file.name, client, provider)
        self.assertEqual([d["name"] for d in used], ["outer", "inner"])
        for edit in (dict(uid=0), dict(unit="Other"), dict(name="outer"), dict(args=[]),
                     dict(type=["data", "option", boolean])):
            changed = dict(client, declarations=[dict(calls[0], **edit)])
            with self.subTest(edit=edit), self.assertRaises(diagnostics.Issue):
                module_api.operations(self.file.name, changed, provider)
        for change in (dict(imports={"Wire": "old"}), dict(interfaces={"Wire": "wrong"}),
                       dict(compiler="other")):
            with self.subTest(edit=change), self.assertRaises(ValueError):
                module_api.operations(self.file.name, dict(client, **change), provider)

    def test_cumulative_cases(self):
        data = self.inspect("let tautology b = b || not b [@@vox.check]")
        budget = derive.Budget(3)
        lower.render("provider.ml", data, budget)
        with self.assertRaisesRegex(diagnostics.Issue, "2 cases with 1 remaining"):
            lower.render("client.ml", data, budget)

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
