"""Private writes across disjoint scheduler ranges, including a short last range."""
from copy import deepcopy
import unittest

import derive
from diagnostics import Issue
from machine_goal import Goal
import machine_parallel
import module_diagnostic
import parallel_runtime
from test_fill import STORE
from test_parallel import ParallelCase, TEMPLATE

COPY = """let correct (xs : int iarray) i y =
  0 <= i && i < Iarray.length xs && y = Iarray.get xs i

let copy (xs : int iarray) =
  let out = Array.make (Iarray.length xs) 0 in
  let _ = Aurox.Scheduler.map ~jobs:8 ~grain:3 (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        out.(i) <- Iarray.get xs i
      done) in
  Iarray.of_array out
[@@vox.ensures_each correct]"""
POOL = COPY.replace("copy (xs", "copy pool (xs").replace(".map ~jobs", ".map ~pool ~jobs")


class Slices(ParallelCase):
    source = COPY

    def test_settings_at_each_entry(self):
        for pool in (False, True):
            for keys in (("jobs",), ("grain",), ("jobs", "grain")):
                with self.subTest(pool=pool, keys=keys):
                    labels = " ".join("~" + k for k in keys)
                    source = (POOL if pool else COPY).replace(" (xs : int iarray) =",
                                                              f" {labels} (xs : int iarray) =")
                    for key in keys:
                        source = source.replace({"jobs": "~jobs:8", "grain": "~grain:3"}[key], "~" + key)
                    mod = self.program(source)
                    site = mod.model()["parallel"]["calls"]["copy"]
                    self.assertEqual(site["lengthParameter"], int(pool) + len(keys))
                    self.assertEqual(site["captures"][0]["parameter"], site["lengthParameter"])
                    for i, key in enumerate(keys):
                        self.assertEqual(site[key]["parameter"], i + int(pool))
                    if "jobs" not in keys:
                        self.assertEqual(site["jobs"], 8)
                    if "grain" not in keys:
                        self.assertEqual(site["grain"], 3)
                    proof = mod.prove(None, derive.Budget(1024))
                    self.assertIn(b"Parallel.allSlices ", proof["Code.antt"])
                    self.assertIn(b"decideRanges", proof["Code/Parallel.antt"])
                    goal = Goal(mod.functions["copy"][0], mod.target)
                    self.assertIn('"vox.Code.Parallel.AllSlices"', goal.expected)
                    self.assertTrue(machine_parallel.law(goal.expected, "copy", slices=True, dynamic=True))
                    self.assertFalse(machine_parallel.law(goal.expected, "copy", slices=True))
                    self.assertFalse(machine_parallel.law(goal.expected, "copy", dynamic=True))

    def test_slice_settings_do_not_reach_worker(self):
        source = COPY.replace("copy (xs", "copy ~jobs ~grain (xs").replace("~jobs:8 ~grain:3", "~jobs ~grain")
        for old, new in [
                ("map ~jobs ~grain", "map ~jobs:grain ~grain:jobs"),
                ("map ~jobs ~grain", "map ~jobs ~grain:jobs"),
                ("map ~jobs ~grain", "map ~jobs:7 ~grain"),
                ("map ~jobs", "map ~jobs:(jobs+1)"),
                ("~jobs ~grain (xs", "~grain ~jobs (xs"),
                ("copy ~jobs ~grain", "copy jobs grain"),
                ("(Iarray.length xs) 0", "(Iarray.length xs) grain"),
                (STORE, "out.(i) <- jobs"),
                (STORE, "let _ = grain in " + STORE)]:
            self.assertEqual(source.count(old), 1)
            with self.subTest(new=new), self.assertRaises(Issue):
                self.program(source.replace(old, new))

    def test_witness_uses_the_actual_labels(self):
        for key, value in (("jobs", 2), ("grain", 1)):
            source = POOL.replace("copy pool ", f"copy pool ~{key} ")
            arg = {"jobs": "~jobs:8", "grain": "~grain:3"}[key]
            mod = self.program(source.replace(arg, "~" + key).replace(STORE, "out.(i) <- 0"))
            with self.subTest(key=key), self.assertRaises(Issue) as failed:
                mod.prove(None, derive.Budget(1024))
            self.assertEqual(failed.exception.code, "V110")
            detail = failed.exception.detail
            self.assertEqual(detail["settings"], {key: value})
            pos = detail["fault"]["position"]
            grain = 1 if key == "grain" else 3
            self.assertEqual(detail["range"]["index"], pos // grain)
            self.assertEqual(detail["range"]["start"], pos // grain * grain)
            code = module_diagnostic.probe("Copy", mod.functions["copy"][0], detail, {}, "correct")
            self.assertIn(f"Copy.copy pool ~{key}:{value} x0", code)

    def test_only_jobs_can_be_configurable(self):
        changed = TEMPLATE.replace("transform (a", "transform ~jobs (a").replace("~jobs:4", "~jobs")
        mod = self.program(COPY + "\n" + changed)
        support = mod.model()["support"]["Code/Parallel.antt"]
        self.assertIn("AllSettings", support)
        self.assertNotIn("AllSlices", support)
        self.assertIn(b"Parallel.everySetting", mod.prove(None, derive.Budget(1024))["Code.antt"])

    def test_same_slot_each_worker(self):
        for text in (COPY, POOL):
            with self.subTest(source=text):
                mod = self.program(text)
                model = mod.model()
                self.assertNotIn("traversals", model)
                self.assertIn("Code/Direct.antt", model["support"])
                self.assertNotIn("Code/Fill.antt", model["support"])
                self.assertIn("singleWrite", model["support"]["Code/Parallel.antt"])
                metadata = model["parallel"]
                self.assertEqual(metadata["runtime"], ["aurox.cmx", "aurox__Parallel.cmx", "aurox__Scheduler.cmx"])
                self.assertEqual(len(metadata["scheduler"]), 30)
                site = metadata["calls"]["copy"]
                self.assertEqual(site["operation"], "Aurox.Scheduler.map")
                self.assertEqual((site["jobs"], site["grain"]), (8, 3))
                self.assertEqual(site["lengthParameter"], int(text == POOL))
                self.assertEqual(site["ranges"]["uid"], self.report["parallel"]["map"]["uid"])
                self.assertEqual(len(site["storage"]["writes"]), 1)
                self.assertEqual([x["name"] for x in site["captures"]], ["xs"])
                self.assertIn("Parallel.slices ", mod.prove(None, derive.Budget(1024))["Code.antt"].decode())
                goal = Goal(mod.functions["copy"][0], mod.target)
                self.assertIn('"vox.Code.Parallel.Slices"', goal.expected)
                self.assertTrue(machine_parallel.law(goal.expected, "copy", slices=True))
                self.assertFalse(machine_parallel.law(goal.expected, "copy", direct=True, fill=True))
                self.assertIn("Direct.Safe", goal.manual()["goal"])

    def test_boundaries_are_the_actual_bindings(self):
        for before, after, message in (
                ("lo to hi", "0 to hi", "lower bound"),
                ("lo to hi", "lo + 1 to hi", "lower bound"),
                ("lo to hi", "hi to hi", "lower bound"),
                ("to hi - 1", "to hi", "upper bound"),
                ("to hi - 1", "to hi - 2", "upper bound"),
                ("to hi - 1", "to lo - 1", "upper bound"),
                ("to hi - 1", "to Iarray.length xs - 1", "upper bound"),
                ("lo to hi - 1", "hi downto lo", "forward loop"),
                ("out.(i)", "out.(i - 1)", "destination"),
                ("out.(i)", "out.(lo)", "destination"),
                (STORE, "if i > 0 then " + STORE, "every branch")):
            with self.subTest(change=after), self.assertRaisesRegex(Issue, message):
                self.program(COPY.replace(before, after))

    def test_cannot_borrow_output_or_change_work(self):
        for edit in (
                COPY.replace(STORE, "out.(i) <- out.(i - 1)"),
                COPY.replace(STORE, "out.(i) <- lo"),
                COPY.replace(STORE, "out.(i) <- hi"),
                COPY.replace(STORE, "let shared = out in shared.(i) <- i"),
                COPY.replace(STORE, STORE + "; " + STORE),
                COPY.replace("done)", "done; out)"),
                COPY.replace("let _ =", "let earlier = Iarray.of_array out in let _ ="),
                COPY.replace("let _ =", "let other = out in let _ ="),
                COPY.replace("let _ =", "let saved ="),
                COPY.replace("~jobs:8", "~jobs:0"),
                COPY.replace("~grain:3", "~grain:0"),
                COPY.replace("copy (xs", "copy g (xs").replace("~grain:3", "~grain:g"),
                COPY.replace("copy (xs", "copy (other : int iarray) (xs").replace(
                    "grain:3 (Iarray.length xs)", "grain:3 (Iarray.length other)").split("[@@")[0]):
            with self.subTest(source=edit), self.assertRaises(Issue):
                self.program(edit)

    def test_passes_with_parallel_init_and_a_guard(self):
        guarded = ("let ok (xs : int iarray) = Iarray.length xs > 0\n" +
                   POOL + "\n[@@vox.requires ok]\n" + TEMPLATE)
        mod = self.program(guarded)
        result = mod.model()
        self.assertEqual(set(result["parallel"]["calls"]), {"transform", "copy"})
        self.assertIn("Checked.under", result["goals"]["copy"]["goal"])
        self.assertIn("Parallel.slices ", mod.prove(None, derive.Budget(1024))["Code.antt"].decode())

    def test_disjoint_writes_still_need_a_safe_read_and_the_promised_value(self):
        for value, kind in (("Iarray.get xs (i + 1)", "bounds"),
                            ("Iarray.get xs i + 1", "overflow"), ("0", "postcondition")):
            with self.subTest(value=value), self.assertRaises(Issue) as failed:
                changed = COPY.replace(STORE, "out.(i) <- " + value)
                self.program(changed).prove(None, derive.Budget(1024))
            self.assertEqual(failed.exception.code, "V110", failed.exception.message)
            self.assertEqual(failed.exception.detail["fault"]["kind"], kind)

    def test_selection_still_checks_runtime_imports(self):
        direct = "let next x = if x < max_int then x + 1 else x"
        with self.assertRaisesRegex(ValueError, "no checked call"):
            self.program(direct)
        with self.assertRaisesRegex(ValueError, "unused range scheduler"):
            self.program(TEMPLATE)
        scoped = dict(self.report, selection={"outside": [{"name": "copy"}]})
        self.assertNotIn("parallel", self.program(direct, report=scoped).model())
        call = self.program(TEMPLATE, report=scoped).model()
        self.assertEqual(call["parallel"]["runtime"], parallel_runtime.link(False))
        self.assertEqual(parallel_runtime.linked(scoped), parallel_runtime.link(True))
        changed = deepcopy(scoped)
        changed["interfaces"]["Aurox__Scheduler"] = "wrong"
        with self.assertRaises(ValueError):
            self.program(TEMPLATE, report=changed)

    def test_mixed_interfaces_and_objects(self):
        for key in ("imports", "interfaces"):
            for unit in ("Aurox", "Aurox__Parallel", "Aurox__Scheduler"):
                for adapter in (False, True):
                    with self.subTest(key=key, unit=unit, adapter=adapter), self.assertRaises(ValueError):
                        changed = deepcopy(self.report)
                        target = changed["parallel"]["scheduler"] if adapter else changed
                        target[key][unit] = "changed"
                        self.program(COPY, report=changed)
        for name in parallel_runtime.EXTRA:
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "runtime object"):
                parallel_runtime.validate_objects(self.report, {**self.objects, name: b"wrong"})
        for key in ("uid", "digest"):
            with self.subTest(key=key), self.assertRaises((Issue, ValueError)):
                changed = deepcopy(self.report)
                changed["parallel"]["map"][key] = "wrong"
                self.program(COPY, report=changed)
        with self.assertRaisesRegex(ValueError, "unused"):
            self.program(TEMPLATE)

    def test_no_reference_to_a_function_needing_a_pool(self):
        direct = "let direct (a : int iarray) = Iarray.map (fun x -> x) a\n[@@vox.same_as copy]"
        with self.assertRaisesRegex(Issue, "direct traversal"):
            self.program(POOL + "\n" + direct)


if __name__ == "__main__":
    unittest.main()
