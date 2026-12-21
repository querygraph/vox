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
import module_diagnostic
import module_project
import parallel_runtime
import policy
import user_program
from test_programs import Capture

TEMPLATE = """let transform (a : int iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> Iarray.get a i)
"""


EACH = """let right (a : int iarray) i y =
  0 <= i && i < Iarray.length a && y = Iarray.get a i
"""


class ParallelCase(Capture):
    source = TEMPLATE

    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp) / "user_input.ml"
            file.write_text(cls.source)
            with module_project.Project(file).inspect() as (_, data, native):
                cls.report = data
                cls.objects = native

    def setUp(self):
        super().setUp()
        for name in parallel_runtime.files(self.report["parallel"]):
            (self.work / name).write_bytes(self.objects[name])

    def program(self, text=TEMPLATE, *, report=None):
        report = report if report is not None else self.report
        items = module_api.declarations(self.file.name, dict(declarations=self.inspect(text)))
        return machine.Module(self.file.name, report, items)

    def check_template(self, goal):
        template = goal["template"]
        self.assertEqual(user_program.manual(template), {"transform"})
        self.assertTrue(template.startswith("proof_transform : Code.Goal_transform\nproof_transform "))
        self.assertIn("Code.finish_transform ", template)
        self.assertEqual(template.count("?"), 1)
        return template


class Calls(ParallelCase):
    def test_worker_precondition(self):
        source = """let positive w (_ : int iarray) = w > 0
let numbered w (a : int iarray) i n =
  w > 0 && i >= 0 && i < Iarray.length a && n = i / w
let transform w (a : int iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> i / w)
[@@vox.requires positive]
[@@vox.ensures_each numbered]
"""
        for pool in (False, True):
            text = source
            if pool:
                text = source.replace("transform w", "transform pool ~jobs ~grain w")
                text = text.replace("~jobs:4 ~grain:8", "~pool ~jobs ~grain")
            with self.subTest(pool=pool):
                program = self.program(text)
                proof = program.prove(None, derive.Budget(128))
                code = proof["Code.antt"].decode()
                self.assertIn("Quotient.run", code)
                self.assertIn("Contract.given (positive", code)
                fn = "AllSettings" if pool else "Verified"
                self.assertIn(f"(Parallel.{fn} (transform", code)
                goal = program.goal("transform")
                self.assertTrue(self.check_template(goal).rstrip().endswith(" ?"))
                signature = goal["goal"]
                self.assertEqual(signature.count("Contract.given"), 3)
                self.assertIn("Checked.under", signature)
                for wrong in (text.replace("w > 0", "w >= 0", 1),
                              text.replace("[@@vox.requires positive]", "")):
                    with self.assertRaises(diagnostics.Issue) as error:
                        self.program(wrong).prove(None, derive.Budget(128))
                    self.assertEqual(error.exception.code, "V110")
                    bad = error.exception.detail
                    self.assertEqual(bad["fault"]["position"], 0)
                    self.assertEqual(bad["fault"]["kind"], "division_by_zero")
                    self.assertEqual(bad["inputs"][0], 0)
                    self.assertEqual("settings" in bad, pool)

    def test_precondition_shape(self):
        bad = "let ready (xs : int iarray) (i : int) = i >= 0\n" + TEMPLATE
        with self.assertRaises(diagnostics.Issue) as error:
            self.program(bad + "[@@vox.requires ready]")
        self.assertEqual(error.exception.code, "V301")

    def test_checked_copy(self):
        source = EACH + TEMPLATE + "[@@vox.ensures_each right]"
        program = self.program(source)
        code = program.prove(None, derive.Budget(96))["Code.antt"].decode()
        self.assertIn("contract_transform", code)
        self.assertIn("(λ i₀. Parallel.ensures (Contract.returns", code)
        self.assertIn("(right lo₀ hi₀ p₀ i₀)) ⊥)", code)
        self.assertIn("Parallel.Verified", code)
        report = program.model()
        rule = report["contracts"]["transform"]["ensures_each"]
        self.assertEqual(rule["uid"], program.functions["right"][0]["uid"])
        self.assertEqual(report["automatic"]["Code.contract_transform"], "transform")
        self.assertIn("Parallel.Safe", report["goals"]["transform"]["goal"])
        self.assertNotIn("~jobs", code)

    def test_position_cannot_capture_a_predicate_named_i(self):
        source = (EACH + TEMPLATE + "[@@vox.ensures_each right]").replace("right", "i")
        code = self.program(source).prove(None, derive.Budget(96))["Code.antt"].decode()
        self.assertIn("(λ i₀. Parallel.ensures", code)
        self.assertIn("(i lo₀ hi₀ p₀ i₀))", code)

    def test_wrong_position(self):
        for pooled in (True, False):
            source = EACH + TEMPLATE + "[@@vox.ensures_each right]"
            if pooled:
                source = source.replace("transform (", "transform pool ~jobs ~grain (")
                source = source.replace("~jobs:4 ~grain:8", "~pool ~jobs ~grain")
            wrong = source.replace("fun i -> Iarray.get a i", "fun _ -> Iarray.get a 0")
            # In a live callback the array cannot be empty.
            self.program(wrong.split("[@@")[0]).prove(None, derive.Budget(96))
            with self.subTest(pooled=pooled), self.assertRaises(diagnostics.Issue) as error:
                self.program(wrong).prove(None, derive.Budget(96))
            self.assertEqual(error.exception.code, "V110")
            row = error.exception.detail
            self.assertEqual(row["fault"]["kind"], "postcondition")
            self.assertEqual(row["fault"]["predicate"], "right")
            self.assertEqual(row["fault"]["position"], 1)
            self.assertEqual(row["fault"]["arguments"], [row["inputs"][0], 1, row["observed"]["value"]])
            self.assertEqual("settings" in row, pooled)

    def test_each_needs_a_result(self):
        inside = "if i < Iarray.length a then Iarray.get a i else invalid_arg \"past\""
        worker = TEMPLATE.replace("Iarray.get a i", inside) + "[@@vox.ensures_each right]"
        self.program(EACH + worker).prove(None, derive.Budget(96))
        with self.assertRaises(diagnostics.Issue) as failure:
            self.program(EACH + worker.replace("i < Iarray", "i > Iarray")).prove(None, derive.Budget(96))
        self.assertEqual(failure.exception.code, "V110")
        self.assertEqual(failure.exception.detail["fault"]["kind"], "raised")

    def test_each_contract_shape(self):
        marker = "[@@vox.ensures_each right]"
        for source in (
            EACH + "let get n = n" + marker,
            EACH + TEMPLATE + marker + "[@@vox.check]",
            TEMPLATE + marker + "\n" + EACH,
            EACH + TEMPLATE + marker.replace("right", "absent"),
            EACH + TEMPLATE + marker.replace("ensures_each", "ensures"),
            "let right (a : int iarray) n = n > 0\n" + TEMPLATE + marker,
            "let right (a : int iarray) i b = i >= 0 && b\n" + TEMPLATE + marker,
            "let right (a : int iarray) (i : int) (x : int) = x\n" + TEMPLATE + marker,
            "let right (a : int iarray) (i : int) b = b > 0\n" + TEMPLATE + marker + marker,
        ):
            with self.subTest(source=source), self.assertRaises(diagnostics.Issue):
                self.program(source)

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
        self.assertIn("λ i live. ?", self.check_template(model["goals"]["transform"]))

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

    def mixed(self, text, law=b"", limit=128):
        report = dict(self.report, declarations=self.inspect(text))
        files = {"source/user_input.antt": law} if law else {}
        return module_project.Project(self.file).proof(files, report, limit)

    def test_data_map(self):
        code = """type 'a box = Box of 'a
let make x = Box x
let take = function Box x -> x
let wrap a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> make (Iarray.get a i))
let read pool a =
  Aurox.Parallel.init ~pool ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> take (Iarray.get a i))
"""
        proof = self.mixed(code)
        module = proof.files["Code.antt"].decode()
        self.assertIn("Parallel.maps (make {A₀ = A₀}) p₀", module)
        self.assertIn("Parallel.mapAt (take {A₀ = A₀})", module)
        self.assertIn("Machine.sameCell", proof.files["Code/Parallel.antt"].decode())
        fields = proof.fields("")
        self.assertEqual(fields["format"], "vox-mixed-1")
        self.assertEqual(fields["groups"], {"machine": ["wrap", "read"], "data": ["make", "take"]})
        site = fields["parallel"]["calls"]["read"]
        self.assertEqual(site["mapping"]["name"], "take")
        self.assertEqual(site["mapping"]["result"], ["param", 0])
        self.assertEqual(site["captures"][0]["parameter"], 1)
        self.assertIn("Code.safe_wrap", proof.targets)
        self.assertIn("Code.Parallel.pooled_init", proof.targets)
        with self.assertRaises(diagnostics.Issue) as error:
            self.mixed(code, limit=1)
        self.assertEqual(error.exception.code, "V402")

    def test_typed_read(self):
        code = """let one x = [x]
let run a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> one (Iarray.get a i))
"""
        proof = self.mixed(code)
        self.assertIn(b"Parallel.maps (one", proof.files["Code.antt"])
        for bad in [code.replace("a i", "a (i+1)"), code.replace("a i", "a 0"),
                    code.replace("(Iarray.get a i)", "(let _ = i + 1 in Iarray.get a i)"),
                    code.replace("Iarray.length a", "Iarray.length a - 1"),
                    code.replace("let run a", "let run a b").replace("get a", "get b"),
                    code.replace("one x = [x]", "one x = [x+1]")]:
            with self.subTest(code=bad), self.assertRaises(diagnostics.Issue) as error:
                self.mixed(bad)
            self.assertEqual(error.exception.code, "V201")

    def test_specialization(self):
        code = """let keep x = x
let copy (a : bool list option iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> keep (Iarray.get a i))
"""
        proof = self.mixed(code)
        module = proof.files["Code.antt"].decode()
        self.assertIn("from std.List use List", module)
        self.assertEqual(module.count("from std.Option use"), 1)
        self.assertIn("Parallel.maps (keep {A₀ = (Option (List Bool))})", module)

    def test_require_data_contract(self):
        code = """let ready = function [] -> false | _::_ -> true
let head = function [] -> None | x::_ -> Some x [@@vox.requires ready]
let fetch a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> head (Iarray.get a i))
"""
        with self.assertRaisesRegex(diagnostics.Issue, "total wrapper"):
            self.mixed(code)
        wrapped = code.replace("let fetch", "let guarded xs = if ready xs then head xs else None\nlet fetch")
        proof = self.mixed(wrapped.replace("-> head (Iarray", "-> guarded (Iarray"))
        self.assertIn("Code.calls_guarded", proof.targets)

    def test_lift_data_proof(self):
        code = """type side = Up | Down
let ok = function Up -> true | Down -> true [@@vox.check]
let good a =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length a)
    (fun i -> ok (Iarray.get a i))
[@@vox.check]
"""
        proof = self.mixed(code)
        self.assertIn(b"Parallel.every (ok) p", proof.files["Code.antt"])
        self.assertIn("Code.check_good", proof.targets)
        self.assertNotIn("lifted_good", proof.targets)
        with self.assertRaisesRegex(diagnostics.Issue, "Boolean data property"):
            self.mixed(code.replace(" [@@vox.check]", ""))
        elem = b"proof_ok : Code.Goal_ok\n"
        proof = self.mixed(code, elem)
        self.assertIn("lifted_good", proof.targets)
        self.assertNotIn("Code.check_good", proof.targets)
        self.assertIn("lifted_good = Code.lift₀good proof_ok", proof.files["Lib.antt"].decode())
        self.assertEqual(set(proof.fields("")["written"]), {"proof_ok"})
        proof = self.mixed(code, elem + b"proof_good : Code.Goal_good\n", limit=0)
        self.assertIn("proof_good", proof.targets)
        self.assertNotIn("lifted_good", proof.targets)
        self.assertEqual(set(proof.fields("")["written"]), {"proof_ok", "proof_good"})

    def test_scheduler_parameters(self):
        example = TEMPLATE.replace("transform", "transform ~jobs ~grain").replace(
            "~jobs:4 ~grain:8", "~jobs ~grain")
        pooled = example.replace("transform", "transform pool").replace("init ~jobs", "init ~pool ~jobs")
        for text, offset in ((example, 0), (pooled, 1)):
            program = self.program(text)
            model = program.model()
            call = model["parallel"]["calls"]["transform"]
            self.assertEqual(call["jobs"]["parameter"], offset)
            self.assertEqual(call["grain"]["parameter"], offset + 1)
            self.assertEqual(call["lengthParameter"], offset + 2)
            self.assertEqual([v["parameter"] for v in call["captures"]], [offset + 2])
            self.assertIn("Parallel.AllSettings", model["goals"]["transform"]["goal"])
            self.assertIn("Parallel.Worker", model["goals"]["transform"]["goal"])
            self.assertIn("badJobs", model["support"]["Code/Parallel.antt"])
            self.assertIn("Parallel.Request", model["code"])
            proof = program.prove(None, derive.Budget(1))
            self.assertIn(b"Parallel.everySetting", proof["Code.antt"])
        self.assertNotIn("badJobs", self.program().model()["support"]["Code/Parallel.antt"])
        changed = deepcopy(self.report)
        chunks = changed["parallel"]["code"]["definitions"][0]["body"]
        test = chunks["args"][0]["args"][0]["args"][0]
        self.assertEqual(test["op"], "Stdlib.<")
        test["args"][1]["args"][0] = 0
        with self.assertRaisesRegex(ValueError, "scheduler grain"):
            self.program(example, report=changed)

    def test_settings_are_independent(self):
        example = TEMPLATE.replace("transform", "transform ~jobs ~grain").replace(
            "~jobs:4 ~grain:8", "~jobs ~grain")
        for bad in [example.replace("~jobs ~grain (a", "jobs grain (a"),
                    example.replace("init ~jobs ~grain", "init ~jobs:grain ~grain:jobs"),
                    example.replace("init ~jobs ~grain", "init ~jobs ~grain:1"),
                    example.replace("init ~jobs ~grain", "init ~jobs ~grain:jobs"),
                    example.replace("init ~jobs", "init ~jobs:(jobs+1)"),
                    example.replace("Iarray.get a i", "let _ = grain in Iarray.get a i"),
                    "let ignore ~jobs ~grain xs = xs",
                    "let id ~something x = x"]:
            with self.subTest(source=bad), self.assertRaises(diagnostics.Issue):
                self.program(bad)

    def test_schedule_property(self):
        statement = '"vox.Code.Parallel.AllSettings" T ("vox.Code.work" lo hi a) P'
        self.assertFalse(machine_parallel.law(statement, "work"))
        self.assertTrue(machine_parallel.law(statement, "work", dynamic=True))
        self.assertFalse(machine_parallel.law(statement, "other", dynamic=True))

    def test_setting_array_predicate(self):
        text = """let inside (table : int iarray) i = 0 <= i && i < Iarray.length table
let get (table : int iarray) i = Iarray.get table i [@@vox.requires inside]
let risky pool ~jobs ~grain xs table =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> get table i)
"""
        program = self.program(text)
        with self.assertRaises(diagnostics.Issue) as error:
            program.prove(None, derive.Budget(32))
        issue = error.exception
        self.assertEqual(issue.code, "V110")
        self.assertEqual(issue.detail["fault"]["predicate"], "inside")
        fn, _ = program.functions["risky"]
        code = module_diagnostic.probe("Copy", fn, issue.detail, {}, "inside")
        self.assertIn("Copy.inside x1 (0)", code)
        self.assertIn("Copy.risky pool ~jobs:2 ~grain:1 x0 x1", code)

    def test_setting_witness(self):
        text = """let risky pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Iarray.get xs i + 1)
"""
        with self.assertRaises(diagnostics.Issue) as error:
            self.program(text).prove(None, derive.Budget(16))
        self.assertEqual(error.exception.code, "V110")
        self.assertEqual(error.exception.detail["settings"], {"jobs": 2, "grain": 1})
        self.assertEqual(error.exception.detail["fault"]["kind"], "overflow")

    def test_pool_claims(self):
        approved = policy.reviewed()["statements"]["antt"]
        audited = {k: approved[v].replace('"vox.', '"vox.Code.Parallel.')
                   for k, v in machine_parallel.POOLED.items()}
        machine_parallel.audit(audited, machine_parallel.POOLED)
        for proof in ("reusable", "restart", "all_returned", "pooled_init"):
            with self.subTest(proof=proof), self.assertRaisesRegex(ValueError, "unreviewed"):
                machine_parallel.audit({**audited, "Code.Parallel." + proof: "wrong"}, machine_parallel.POOLED)

    def test_worker_reuses_safety_only(self):
        helper = "let clip n = Int.min 100 (max 0 n)\n"
        worker = TEMPLATE.replace("Iarray.get a i", "clip (Iarray.get a i)")
        module = self.program(helper + worker)
        code = module.prove(None, derive.Budget(64))["Code.antt"].decode()
        self.assertIn("(safe_clip ", code.split("pub safe_transform :", 1)[1])
        # A legal index and a safe result need not satisfy the requested property.
        source = EACH + helper + worker + "[@@vox.ensures_each right]"
        with self.assertRaises(diagnostics.Issue) as error:
            self.program(source).prove(None, derive.Budget(64))
        self.assertEqual(error.exception.code, "V110")
        self.assertEqual(error.exception.detail["fault"]["kind"], "postcondition")

    def test_worker_assertions(self):
        def worker(body):
            return self.program(TEMPLATE.replace("Iarray.get a i", body))

        ok = worker("assert (i < Iarray.length a); if i >= 0 then Iarray.get a i else assert false")
        code = ok.prove(None, derive.Budget(64))["Code.antt"].decode()
        self.assertIn("Checked.require", code)
        self.assertIn("Checked.stop", code)
        self.assertEqual(len(ok.model()["assertions"]["transform"]), 2)
        for body in ["assert (i > 0); Iarray.get a i", "if i > 0 then Iarray.get a i else assert false"]:
            with self.subTest(body=body), self.assertRaises(diagnostics.Issue) as error:
                worker(body).prove(None, derive.Budget(64))
            fault = error.exception.detail["fault"]
            self.assertEqual(fault["kind"], "assertion")
            self.assertEqual(fault["position"], 0)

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
