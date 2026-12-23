"""Connect modules through interfaces and data libraries in the same run."""
from copy import deepcopy
from pathlib import Path
import tempfile
import unittest

import capture
from diagnostics import Issue
import machine_link
import module_api
import module_build
import module_project

COUNTER = """let room x = x < max_int
let advanced (x : int) y = x < y
let step (x : int) = x + 1
"""
COUNTER_API = """val room : int -> bool
val advanced : int -> int -> bool
val step : int -> int [@@vox.requires room] [@@vox.ensures advanced]
"""
CLIENT = """let room x = x <= max_int
let advance x = if Counter.room x then Counter.step x else x
let forward x = advance x >= x [@@vox.check]
"""
ARRAY = """let inside xs i = i >= 0 && i < Iarray.length xs
let read xs i = Iarray.get xs i
"""
ARRAY_API = """val inside : 'a iarray -> int -> bool
val read : 'a iarray -> int -> 'a [@@vox.requires inside]
"""


class DataProviders(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        inspector = module_build.Inspector(
            tool=(capture.OUT / "native/vox/inspect.exe").resolve(), inputs=capture.inputs(),
            config=module_build.compiler_info(module_build.native()))
        cls.project = module_project.Project(Path("dispatch.ml"), [module_project.Project(Path("pack.ml"))])
        cls.files = {
            "source/pack.mli": b"""type 'a item = Item of 'a
val tag : 'a -> 'a item
val done_all : 'a item -> bool [@@vox.check]
""",
            "source/pack.ml": b"""type 'a item = Item of 'a
let tag x = Item x
let done_all = function Item _ -> true
""",
            "source/dispatch.mli": b"""val items : 'a iarray -> 'a Pack.item iarray
val complete : 'a Pack.item iarray -> bool iarray [@@vox.check]
""",
            "source/dispatch.ml": b"""let items a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> Pack.tag (Iarray.get a i))

let complete a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> Pack.done_all (Iarray.get a i))
"""}
        with tempfile.TemporaryDirectory(prefix="vox-typed-provider-") as tmp:
            cls.report, _ = cls.project.compile(Path(tmp), cls.files, inspector=inspector)

    def proof(self, report=None, hand=False):
        files = self.files.copy()
        if hand:
            files["source/pack.antt"] = b"proof_done_all : Code.Goal_done_all\n"
        return self.project.proof(files, report or self.report, 128)

    def test_imported_shape(self):
        proof = self.proof()
        record = proof.fields("")
        caller = proof.files["Code.antt"].decode()
        self.assertIn("Machine.Buffer (Provider.Code.item A₀)", caller)
        self.assertIn("Parallel.maps (Provider.Code.tag {A₀ = A₀})", caller)
        self.assertIn("Provider.witness₀done_all A₀", caller)
        self.assertIn("Provider.Code.check_done_all", proof.targets)
        self.assertIn("Code.check_complete", proof.targets)
        self.assertEqual(record["dependency"]["families"], {"item": "Pack.item"})
        site = record["parallel"]["calls"]["items"]["mapping"]
        self.assertEqual(site["unit"], "Pack")
        self.assertEqual(site["uid"], record["dependency"]["operations"][0]["uid"])
        self.assertNotEqual(site["implementationUid"], site["uid"])

    def test_proof_names(self):
        proof = self.proof(hand=True)
        self.assertIn("Provider.proof_done_all", proof.targets)
        self.assertNotIn("Provider.Code.check_done_all", proof.targets)
        self.assertIn(b" = proof_done_all", proof.files["Provider.antt"])
        self.assertIn("Provider.proof_done_all", proof.fields("")["written"])
        provider = proof.arithmetic.provider
        claims = {"proof_done_all": "done_all"}
        for bad in ['"vox.Code.Goal_done_all"', 'A → "vox.Provider.Code.Goal_done_all"']:
            with self.assertRaisesRegex(ValueError, "exactly"):
                provider.audit(claims, {"proof_done_all": bad}, "Provider.Code")

    def test_wrong_provider(self):
        for key in ("imports", "interfaces"):
            broken = deepcopy(self.report)
            broken[key]["Pack"] = "other"
            with self.assertRaisesRegex(ValueError, "must import"):
                self.proof(broken)
        for key, value in [("unit", "Another"), ("uid", "wrong")]:
            broken = deepcopy(self.report)
            call = next(module_api.imports(broken["declarations"]))
            call[key] = value
            with self.assertRaises(Issue) as failure:
                self.proof(broken)
            self.assertEqual(failure.exception.code, "V301")

    def test_type_paths(self):
        for value in [["data", "Another.item", ["param", 0]], ["data", "Pack.item"]]:
            broken = deepcopy(self.report)
            for record in (broken, broken["signature"]):
                record["declarations"][0]["output"][2] = value
            with self.assertRaisesRegex(Issue, "exported type"):
                self.proof(broken)
        broken = deepcopy(self.report)
        next(module_api.imports(broken["declarations"]))["type"] = ["data", "bool"]
        with self.assertRaisesRegex(Issue, "element types"):
            self.proof(broken)

    def test_budget_shared(self):
        with self.assertRaises(Issue) as failure:
            self.project.proof(self.files, self.report, 2)
        self.assertEqual(failure.exception.code, "V402")
        model = self.project.preview(self.report, 0, goals_only=True)
        self.assertIn("Parallel.maps", model["goals"]["items"]["goal"])
        self.assertIn("Goal_done_all", model["providerCode"])


class Pairs(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.inspector = module_build.Inspector(
            tool=(capture.OUT / "native/vox/inspect.exe").resolve(), inputs=None,
            config=module_build.compiler_info(module_build.native()))

    def build(self, source=CLIENT, dependency=COUNTER, signature=COUNTER_API):
        self.library = module_project.Project(Path("counter.ml"), offered=True)
        self.project = module_project.Project(Path("counter_client.ml"), [self.library])
        self.files = {"source/counter_client.ml": source.encode(),
                      "source/counter.ml": dependency.encode(), "source/counter.mli": signature.encode()}
        with tempfile.TemporaryDirectory(prefix="vox-link-") as folder:
            report, _ = self.project.compile(Path(folder), self.files, inspector=self.inspector)
        return report

    def proof(self, report):
        return self.project.proof(self.files, report, 4096)

    def supplied(self, report):
        """The library's own run, from the same capture."""
        return self.library.proof(self.files, module_api.library(report), 4096)

    def test_bindings(self):
        report = self.build()
        model = self.project.preview(report, 0)
        self.assertIn("Checked.require (Of_Counter.run₀_room lo₀ hi₀ a₀) (given₀Counter₀step ", model["code"])
        operations = model["libraries"]["Counter"]["operations"]
        self.assertEqual([d["name"] for d in operations], ["room", "step"])
        self.assertIn("Rule₀step", model["interfaces"]["Interface/Of_Counter.antt"])
        fields = self.proof(report).fields("log")
        self.assertEqual(fields["format"], "vox-machine-graph-1")
        self.assertEqual(fields["libraries"], model["libraries"])
        self.assertEqual(fields["assumes"], {"advance": ["Counter.step"], "forward": ["Counter.step"]})
        self.assertEqual(fields["proved"], ["Counter"])

    def test_both_sides_of_an_interface(self):
        report = self.build()
        client, library = self.proof(report), self.supplied(report)
        path = "Interface/Of_Counter.antt"
        self.assertEqual(client.files[path], library.files[path])
        self.assertIn("keeps_step", library.targets)
        self.assertNotIn("keeps_step", client.targets)
        self.assertIn("Code.check_forward", client.targets)
        # The caller cannot see how the library computes its answer.
        self.assertFalse(any(b"run\xe2\x82\x80_step" in data for data in client.files.values()))
        self.assertIn(b"run\xe2\x82\x80_step", library.files["Code.antt"])
        proofs = [side.fields("log") for side in (client, library)]
        machine_link.agree(proofs)
        self.assertEqual(proofs[0]["relies"], proofs[1]["offers"])
        with self.assertRaisesRegex(ValueError, "does not establish"):
            machine_link.agree(proofs[:1])
        with self.assertRaisesRegex(ValueError, "does not establish"):
            machine_link.agree([proofs[0], dict(proofs[1], offers={"Counter": "0" * 64})])

    def test_private_edit_keeps_the_caller(self):
        before = self.proof(self.build())
        after = self.proof(self.build(dependency=COUNTER.replace("= x + 1", "= let y = x in y + 1")))
        self.assertEqual(before.files, after.files)
        weaker = self.proof(self.build(dependency=COUNTER.replace("x < y", "x <= y")))
        self.assertNotEqual(before.files["Interface/Of_Counter.antt"], weaker.files["Interface/Of_Counter.antt"])

    def test_undeclared_library(self):
        report = self.build()
        with self.assertRaisesRegex(Issue, "Add counter.ml to the libraries it uses"):
            machine_link.undeclared("counter_client.ml", report, [])

    def test_identity(self):
        record = self.build()
        for key in ("imports", "interfaces"):
            report = deepcopy(record)
            report[key]["Counter"] = "different"
            with self.assertRaisesRegex(ValueError, "must import"):
                self.proof(report)
        for key, value, code in [("uid", "different", "V301"), ("unit", "Wrong", "V301"),
                                 ("type", ["data", "int"], "V201")]:
            report = deepcopy(record)
            item = next(module_api.imports(report["declarations"]))
            self.assertEqual(item["name"], "room")
            item[key] = value
            with self.assertRaises(Issue) as problem:
                self.proof(report)
            self.assertEqual(problem.exception.code, code)

    def test_guard_belongs_to_library(self):
        report = self.build(CLIENT.replace("Counter.room", "room"))
        with self.assertRaises(Issue) as failure:
            self.proof(report)
        issue = failure.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(issue.detail["fault"]["unit"], "Counter")
        self.assertEqual(issue.detail["fault"]["predicate"], "room")
        self.assertEqual(issue.detail["inputs"], [issue.detail["target"]["maximum"]])

    def test_broken_library(self):
        # The caller relies on the rule. Only the library's own run can refuse it.
        report = self.build(dependency=COUNTER.replace("= x + 1", "= x"))
        self.proof(report)
        with self.assertRaises(Issue) as failure:
            self.supplied(report)
        issue = failure.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(str(issue.path), "counter.ml")
        self.assertEqual(issue.detail["fault"]["predicate"], "advanced")

    def test_imported_name_is_not_a_local_proof(self):
        client = "let step (x : int) = 0\nlet same n = Counter.step n\nlet via n = Counter.via n"
        counter = "let step (x : int) = x\nlet via n = step n"
        signature = "val step : int -> int\nval via : int -> int"
        proof = self.proof(self.build(client, counter, signature))
        code = proof.files["Code.antt"].decode()
        self.assertNotIn("(safe_step ", code.split("pub safe_same :", 1)[1])

    def test_private_name_does_not_capture(self):
        report = self.build(dependency=COUNTER.replace("let room x = x < max_int",
                                                       "let advance n = n < max_int\nlet room x = advance x"))
        self.assertIn("Code.safe_advance", self.proof(report).targets)
        self.assertIn("Code.safe_advance", self.supplied(report).targets)

    def test_two_instances(self):
        text = """let read xs i = if Counter.inside xs i then Some (Counter.read xs i) else None
let first (xs : int iarray) = read xs 0
let enabled (xs : bool iarray) = read xs 0
"""
        report = self.build(text, ARRAY, ARRAY_API)
        proof = self.proof(report)
        self.assertIn(b"Of_Counter.", proof.files["Code.antt"])
        self.assertIn("Code.safe_first", proof.targets)
        self.assertIn("Code.safe_enabled", proof.targets)

    def test_share_only_the_right_proof(self):
        report = self.build()
        self.files["source/counter.antt"] = b"proof_step : Code.Goal_step\nproof_step = ?\n"
        self.files["source/counter_client.antt"] = b"proof_room : Code.Goal_room\nproof_room = ?\n"
        client, library = self.proof(report), self.supplied(report)
        self.assertNotIn("proof_step", client.targets)
        self.assertEqual({"proof_room"}, set(client.fields("x")["written"]))
        self.assertEqual({"proof_step"}, set(library.fields("x")["written"]))
        # A handwritten proof of the contract also supports the rule for callers.
        lib = library.files["Lib.antt"].decode()
        self.assertIn(self.files["source/counter.antt"].decode(), lib)
        self.assertIn("(proof_step ", lib.split("keeps_step", 1)[1])
        for symbol in ('"vox.Interface.Goal_step"', '"Prim.Unit" → "vox.Code.Goal_step"'):
            targets = {name: fn for name, fn in library.arithmetic.automatic.items() if fn != "step"}
            targets = {"proof_step": "step", **targets}
            with self.assertRaisesRegex(ValueError, "exactly the generated type"):
                library.arithmetic.audit(targets, {"proof_step": symbol})

    def test_library_law(self):
        report = self.build(signature=COUNTER_API + "[@@vox.law]\n")
        self.proof(report)
        with self.assertRaisesRegex(Issue, "requires law_step"):
            self.supplied(report)

    def test_target_and_limits(self):
        report = self.build()
        wrong = deepcopy(report)
        wrong["arrayLimit"] -= 1
        with self.assertRaisesRegex(ValueError, "different native targets"):
            self.proof(wrong)
        with self.assertRaises(Issue) as limit:
            self.project.proof(self.files, report, 1)
        self.assertEqual(limit.exception.code, "V402")
        self.assertIn("advance", self.project.preview(report, 0, goals_only=True)["goals"])

    def test_rule_from_further_down(self):
        """A module can call a visible function that relies on a library it doesn't name."""
        base = module_project.Project(Path("base.ml"), offered=True)
        middle = module_project.Project(Path("middle.ml"), [base], offered=True)
        top = module_project.Project(Path("top.ml"), [middle])
        files = {"source/base.mli": b"val up : int -> int -> bool\nval bump : int -> int [@@vox.ensures up]",
                 "source/base.ml": b"let up (x : int) answer = answer >= x\nlet bump x = if x < 9 then x + 1 else x",
                 "source/middle.mli": b"val go : int -> int\nval twice : int -> int",
                 "source/middle.ml": b"let go x = Base.bump x\nlet twice x = go x",
                 "source/top.ml": b"let last x = Middle.twice x"}
        with tempfile.TemporaryDirectory(prefix="vox-link-") as folder:
            report, _ = top.compile(Path(folder), files, inspector=self.inspector)
        code = top.proof(files, report, 4096).files["Code.antt"].decode()
        self.assertIn("use vox.Interface.Of_Middle\nuse vox.Interface.Of_Base\n", code)
        # The final call in twice reuses the range theorem of go, with the rule that it assumes.
        supplied = middle.proof(files, report["libraries"][1] | {"libraries": report["libraries"][:1]}, 4096)
        self.assertIn(b"(safe_go given\xe2\x82\x80Base\xe2\x82\x80bump ", supplied.files["Code.antt"])

    def test_type_parameter_gives_no_range(self):
        # With machine arithmetic in the library, its callers only see the rules.
        impl = "let any (x : 'a) (answer : 'a) = true\nlet same x = x\nlet small x = x < 9"
        api = "val any : 'a -> 'a -> bool\nval same : 'a -> 'a [@@vox.ensures any]\nval small : int -> bool"
        report = self.build("let f (x : int) = Counter.same x", impl, api)
        with self.assertRaisesRegex(Issue, "f needs a proof of a result within min_int and max_int"):
            self.proof(report)

    def test_propagate_linear_bounds(self):
        impl = "let room x = x <= max_int - 5\nlet more x = x + 5"
        api = "val room : int -> bool\nval more : int -> int [@@vox.requires room]"
        text = "let f x = if Counter.room x then Counter.more x else x"
        report = self.build(text, impl, api)
        package = self.proof(report)
        # The caller sees the definition of a function without a rule.
        self.assertIn(b"magnitude5", package.files["Code/Digits.antt"])
        self.assertEqual(package.fields("log")["relies"], {})


if __name__ == "__main__":
    unittest.main()
