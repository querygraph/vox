"""Check a typed caller against the exact scheduler in its build."""
from copy import deepcopy
from pathlib import Path
import tempfile
import unittest

import derive
import diagnostics
import machine
import machine_parallel
import module_api
import module_project
import parallel_runtime
import policy
from test_programs import Capture

TEMPLATE = """let transform (a : int iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> Iarray.get a i)
"""


class Calls(Capture):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp) / "user_input.ml"
            file.write_text(TEMPLATE)
            with module_project.Project(file).inspect() as (_, data, native):
                cls.report = data
                cls.objects = native

    def setUp(self):
        super().setUp()
        for name in parallel_runtime.FILES:
            (self.work / name).write_bytes(self.objects[name])

    def program(self, text=TEMPLATE, *, report=None):
        report = report if report is not None else self.report
        items = module_api.declarations(self.file.name, dict(declarations=self.inspect(text)))
        return machine.Module(self.file.name, report, items)

    def test_call_and_permission(self):
        program = self.program()
        model = program.model()
        details = model["parallel"]
        site = details["calls"]["transform"]
        self.assertEqual(site["declaration"], self.report["parallel"]["interface"]["uid"])
        self.assertEqual((site["lengthParameter"], site["jobs"], site["grain"]), (0, 4, 8))
        self.assertEqual([p["name"] for p in site["captures"]], ["a"])
        self.assertEqual(site["failures"], [])
        self.assertEqual(details["runtime"], ["aurox.cmx", "aurox__Parallel.cmx"])
        self.assertEqual(len(details["scheduler"]), 12)
        self.assertIn("no asynchronous cancellation", " ".join(details["assumptions"]))
        files = program.prove(None, derive.Budget(1))
        self.assertEqual(files["Code/Parallel.antt"].decode(), model["support"]["Code/Parallel.antt"])
        self.assertIn("Parallel.verify (transform", files["Code.antt"].decode())
        self.assertIn("⊥", files["Code.antt"].decode())
        self.assertIn("λ i live. ?", model["goals"]["transform"]["template"])

    def test_identity(self):
        for key, name in [("imports", "Aurox"), ("imports", "Aurox__Parallel"),
                          ("interfaces", "Aurox"), ("interfaces", "Aurox__Parallel")]:
            with self.subTest(key=key, name=name), self.assertRaises(ValueError):
                altered = deepcopy(self.report)
                altered[key][name] = "different"
                self.program(report=altered)
        for key in ("intBits", "arrayLimit"):
            with self.subTest(key=key), self.assertRaises(ValueError):
                altered = deepcopy(self.report)
                altered["parallel"]["code"][key] -= 1
                self.program(report=altered)
        missing = deepcopy(self.report)
        del missing["parallel"]
        with self.assertRaisesRegex(ValueError, "checked Aurox"):
            self.program(report=missing)
        altered = deepcopy(self.report)
        altered["parallel"]["interface"]["uid"] += "1"
        with self.assertRaises(diagnostics.Issue) as error:
            self.program(report=altered)
        self.assertEqual(error.exception.code, "V301")
        for name in parallel_runtime.FILES:
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "runtime object"):
                parallel_runtime.validate_objects(self.report, {**self.objects, name: b"wrong"})

    def test_reject_effects(self):
        for changed in [
            TEMPLATE.replace("~grain:8", "~grain:0"),
            TEMPLATE.replace("~jobs:4", "~jobs:(Iarray.length a)"),
            TEMPLATE.replace("Iarray.length a", "Iarray.length a + 1"),
            TEMPLATE.replace("Iarray.get a i", 'let _ = print_endline "effect" in i'),
            TEMPLATE.replace("Iarray.get a i", 'let _ = ref i in i'),
            TEMPLATE.replace("Iarray.get a i", "Iarray.unsafe_get a i"),
            TEMPLATE.replace("Iarray.get a i", "let b = Iarray.to_array a in b.(i)"),
            TEMPLATE.replace("Iarray.get a i", 'let _ = invalid_arg "cancel" in i'),
            TEMPLATE.replace("Iarray.get a i", 'failwith "cancel"'),
            TEMPLATE.replace("Iarray.get a i", 'invalid_arg (string_of_int i)'),
            TEMPLATE.replace("Iarray.get a i", "Domain.cpu_relax ()"),
            TEMPLATE.replace("Iarray.get a i", "Aurox.Parallel.init ~jobs:1 ~grain:1 i (fun j -> j)"),
            TEMPLATE.replace("iarray) =", "iarray) pool =").replace("~jobs:4", "~pool ~jobs:4"),
            'let transform a = Iarray.length a\nlet f (x : int) = invalid_arg "outside"',
        ]:
            with self.subTest(changed=changed), self.assertRaises(diagnostics.Issue):
                self.program(changed)

    def test_pooled(self):
        pooled = TEMPLATE.replace("transform", "transform pool").replace("~jobs:4", "~pool ~jobs:4")
        program = self.program(pooled)
        result = program.model()
        site = result["parallel"]["calls"]["transform"]
        self.assertEqual((site["pool"]["parameter"], site["lengthParameter"]), (0, 1))
        self.assertEqual(site["pool"]["name"], "pool")
        self.assertEqual(site["captures"][0]["parameter"], 1)
        self.assertIn("Code.Parallel.pooled_init", result["parallel"]["scheduler"])
        self.assertEqual(set(program.scheduler), set(machine_parallel.POOLED))
        self.assertIn("order positive (reused", result["support"]["Code/Parallel.antt"])
        self.assertNotIn("reused", self.program().model()["support"]["Code/Parallel.antt"])
        self.assertEqual(result["goals"], self.program().model()["goals"])
        program.prove(None, derive.Budget(128))

        altered = deepcopy(self.report)
        del altered["parallel"]["code"]["pool"]
        with self.assertRaisesRegex(ValueError, "pool"):
            self.program(pooled, report=altered)
        for code in [pooled.replace("~pool", "~pool:(let other = pool in other)"),
                     pooled.replace("pool (a", "pool (other : Aurox.Parallel.pool) (a"),
                     pooled.replace("Iarray.get a i", "let _ = pool in Iarray.get a i"),
                     "let f (pool : Aurox.Parallel.pool) = true",
                     "let f (pool : Aurox.Parallel.pool) = pool"]:
            with self.subTest(source=code), self.assertRaises(diagnostics.Issue):
                self.program(code)

    def test_pool_claims(self):
        approved = policy.reviewed()["statements"]["antt"]
        audited = {k: approved[v].replace('"vox.', '"vox.Code.Parallel.')
                   for k, v in machine_parallel.POOLED.items()}
        machine_parallel.audit(audited, machine_parallel.POOLED)
        for proof in ("reusable", "restart", "all_returned", "pooled_init"):
            with self.subTest(proof=proof), self.assertRaisesRegex(ValueError, "unreviewed"):
                machine_parallel.audit({**audited, "Code.Parallel." + proof: "wrong"}, machine_parallel.POOLED)

    def test_index_and_exceptions(self):
        text = TEMPLATE.replace("Iarray.get a i", r'if i < 1 then invalid_arg "\000\255" else i')
        program = self.program(text)
        site = program.model()["parallel"]["calls"]["transform"]
        self.assertEqual(site["captures"], [])
        self.assertEqual(site["failures"][0]["message"], [0, 255])
        program.prove(None, derive.Budget(2))
        for changed, kind in [
            (TEMPLATE.replace("a i)", "a (i+1))"), "bounds"),
            (TEMPLATE.replace("a i)", "a i + 1)"), "overflow"),
            (TEMPLATE.replace("Iarray.get a i", "i = 0") + "[@@vox.check]", "property"),
            (text.replace("else i)", "else true)") + "[@@vox.check]", "raised"),
        ]:
            with self.subTest(kind=kind), self.assertRaises(diagnostics.Issue) as error:
                self.program(changed).prove(None, derive.Budget(16))
            self.assertEqual(error.exception.code, "V110")
            fault = error.exception.detail["fault"]
            self.assertEqual(fault["kind"], kind)
            self.assertEqual(fault["position"], 1 if kind == "property" else 0)

    def test_law_names_the_computation(self):
        law = machine_parallel.law
        app = '"vox.Code.Parallel.Verified" ("std.List.List" A) '
        self.assertTrue(law(app + '("vox.Code.copy" lo hi a) P', "copy"))
        self.assertFalse(law(app + '("vox.Code.other" lo hi a) ("vox.Code.copy" x)', "copy"))
        self.assertFalse(law(app + '("vox.Code.copyMore" lo hi a) P', "copy"))
        self.assertFalse(law('"vox.Checked" ("vox.Code.copy" lo hi a)', "copy"))

    def test_locked_statements(self):
        approved = policy.reviewed()["statements"]["antt"]
        claims = {k: approved[v].replace('"vox.', '"vox.Code.Parallel.')
                  for k, v in machine_parallel.CLAIMS.items()}
        machine_parallel.audit(claims)
        for name, statement in claims.items():
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "scheduler statement"):
                machine_parallel.audit({**claims, name: statement.replace('"vox.Code.Parallel.', '"vox.')})


if __name__ == "__main__":
    unittest.main()
