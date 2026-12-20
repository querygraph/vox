"""Adversarial tests use copies. Never edit a previously checked build."""
from copy import deepcopy
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import replay
import check
import cli
import diagnostics
import evidence
import first
import first_checks
import policy
import model
import operands
import recall
import ranked
import queries
import snapshot
import batch
import tables
from capture import OUT


class Evidence(unittest.TestCase):
    def setUp(self):
        self.capture = json.loads((OUT / "capture.json").read_bytes())
        self.model = json.loads((OUT / "model.json").read_bytes())
        self.program, _ = replay.validate(self.capture, self.model)

    def test_previous_result(self):
        for field, corrupt in [
            ("intBits", 31), ("arrayLimit", 5), ("imports", {}),
            ("definitions", []), ("artifacts", {}), ("slots", {"worker": {}}),
        ]:
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "build identities"):
                replay.validate({**self.capture, field: corrupt}, self.model)
        changed = deepcopy(self.model)
        changed["program"]["range"] = ["lit", 0]
        with self.assertRaisesRegex(ValueError, "model does not match"):
            replay.validate(self.capture, changed)

    def test_contract(self):
        source = replay.render(self.program, "lean")
        for before, after in [
            (b"count M A [g,n] countTree (chunks n g) := by", b"True := by"),
            (b"(hg : 0 < g)", b"(hg : 1 < g)"),
        ]:
            with self.assertRaisesRegex(ValueError, "contract mismatch"):
                replay.checked_source("lean", self.program, source.replace(before, after))
        antt = replay.render(self.program, "antt")
        with self.assertRaisesRegex(ValueError, "contract mismatch"):
            replay.checked_source("antt", self.program, antt.replace(
                b"countTree (chunks n g)", b"countTree zero"))

    def test_worker_budget(self):
        def probe(n, calls):
            return dict(slotProbe=[dict(capacity=n, jobs=j, cases=24) for j in (1, 8)],
                        readerProbe=dict(capacity=n, passed=True),
                        mailboxProbe=dict(workers=n-1, calls=calls, batches=96))
        self.assertEqual(evidence.worker_budget(probe(1, 0), 1, "vox"), 1)
        self.assertEqual(evidence.worker_budget(probe(8, 368), 8, "vox"), 8)
        with self.assertRaisesRegex(ValueError, "native capacity"):
            evidence.worker_budget(probe(8, 368), 1, "vox")
        with self.assertRaisesRegex(ValueError, "dispatcher probe"):
            evidence.worker_budget(probe(1, 1), 1, "aurox")

    def test_publication(self):
        init = replay.render(self.program, "init")
        for old, new in [(b"retires p d held = suc d < p", b"retires p d held = d < p"),
                         (b"Joined n g p k phases", b"Joined n g zero k phases")]:
            with self.assertRaisesRegex(ValueError, "contract mismatch"):
                replay.checked_source("init", self.program, init.replace(old, new))

    def test_first_witnesses(self):
        first_checks.check_evidence(self.capture)
        with self.assertRaisesRegex(ValueError, "First.select probe"):
            first_checks.check_evidence({**self.capture, "firstProbe": "passed"})
        controls = self.capture["tests"]["first"]
        for name in controls:
            with self.subTest(name=name), self.assertRaises(ValueError):
                first_checks.check_rejections({k: v for k, v in controls.items() if k != name})
        damaged = deepcopy(controls)
        damaged["miss"]["actual"] = damaged["miss"]["expected"]
        with self.assertRaisesRegex(ValueError, "counterexample"):
            first_checks.check_rejections(damaged)

    def test_first_operands(self):
        source = replay.render(self.program, "first")
        contract = replay.CONTRACTS["first"]
        negatives = dict(replay.negative_programs(contract, source, self.program))
        self.assertEqual(set(negatives), {"first_" + key for key in first.TERMS})
        for role in first.TERMS:
            with self.subTest(role=role):
                alternate = {**self.program, "first": first.RULE.alternate(role)}
                changed = replay.render(alternate, "first")
                self.assertEqual(changed, negatives["first_" + role])
                with self.assertRaisesRegex(ValueError, "contract mismatch"):
                    replay.checked_source("first", self.program, changed)
                bad = dict(first.EXPECTED)
                bad[role] = "rev\nextra = refl"
                with self.assertRaisesRegex(ValueError, "unknown First.select"):
                    replay.render({**self.program, "first": bad}, "first")
        with self.assertRaisesRegex(ValueError, "wrong First.select"):
            replay.render({**self.program, "first": {}}, "first")
        tree = deepcopy(self.capture["aurox"]["first"])
        events = tree["first"]["events"]
        for index in range(len(events)):
            trial = deepcopy(tree)
            trial["first"]["events"][index]["op"] = "unknown"
            with self.subTest(index=index), self.assertRaises(ValueError):
                first.decode(trial)
        events.append(events[-1])
        with self.assertRaises(ValueError):
            first.decode(tree)

    def test_batch(self):
        batch.check_evidence(self.capture)
        source = replay.render(self.program, "batch")
        controls = dict(replay.negative_programs(replay.CONTRACTS["batch"], source, self.program))
        for role in batch.EXPECTED:
            changed = {**self.program, "batch": batch.RULE.alternate(role)}
            self.assertEqual(replay.render(changed, "batch"), controls["batch_" + role])
            changed["batch"][role] = 0
            with self.assertRaisesRegex(ValueError, "unknown First.batch"):
                replay.render(changed, "batch")
        for name in self.capture["tests"]["batch"]:
            broken = deepcopy(self.capture)
            del broken["tests"]["batch"][name]
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, "First.batch controls"):
                batch.check_evidence(broken)
        with self.assertRaisesRegex(ValueError, "First.batch probe"):
            batch.check_evidence({**self.capture, "batchProbe": "ok"})
        for field in ("imports", "interfaces"):
            for base in ("parallel", "snapshot"):
                app = deepcopy(self.capture["aurox"])
                app["first"][field][app[base]["unit"]] = "old"
                with self.subTest(field=field, base=base), self.assertRaisesRegex(ValueError, "Aurox import"):
                    evidence.check_app_imports(app)
        self.assertIn("batch_pooled", cli.explain("First.batch", "aurox", True)["claims"])

    def test_snapshot_protocol(self):
        snapshot.check_evidence(self.capture)
        source = replay.render(self.program, "snapshot")
        contract = replay.CONTRACTS["snapshot"]
        negatives = dict(replay.negative_programs(contract, source, self.program))
        for role in snapshot.EXPECTED:
            mutated = {**self.program, "snapshot": snapshot.RULE.alternate(role)}
            self.assertEqual(replay.render(mutated, "snapshot"), negatives["snapshot_" + role])
            mutated["snapshot"][role] = ["newView"]
            with self.assertRaisesRegex(ValueError, "unknown Snapshot.publish"):
                replay.render(mutated, "snapshot")
        for name in self.capture["tests"]["snapshot"]:
            damaged = deepcopy(self.capture)
            del damaged["tests"]["snapshot"][name]
            with self.subTest(missing=name), self.assertRaisesRegex(ValueError, "Snapshot controls"):
                snapshot.check_evidence(damaged)
        damaged = deepcopy(self.capture)
        damaged["aurox"]["viewApi"] = "wrong"
        with self.assertRaisesRegex(ValueError, "Snapshot interface"):
            snapshot.check_evidence(damaged)
        with self.assertRaisesRegex(ValueError, "Snapshot probe"):
            snapshot.check_evidence({**self.capture, "snapshotProbe": "ok"})
        self.assertIn("snapshot_no_aba", cli.explain("Snapshot.publish", "aurox", True)["claims"])

    def test_release_probes(self):
        profile = "vox" if "recall" in self.capture else "aurox"
        ref = evidence.client_probes(self.capture, profile)
        self.assertIs(ref["snapshotProbe"], True)
        sample = deepcopy(self.capture)
        for capacity, writers, total in [(1, 1, 1024), (2, 2, 2048), (8, 8, 8192), (16, 8, 8192)]:
            with self.subTest(capacity=capacity):
                for slot in sample["slotProbe"]:
                    slot["capacity"] = capacity
                text = f"{writers} snapshot writers, {total} committed updates. Retained views stayed stable."
                sample["snapshotProbe"] = text
                self.assertEqual(evidence.client_probes(sample, profile), ref)
                for bad in (text.replace(f"{writers} snapshot", "0 snapshot"),
                            text.replace(str(total), str(total - 1)),
                            text.replace("stayed stable", "changed")):
                    sample["snapshotProbe"] = bad
                    with self.assertRaisesRegex(ValueError, "Snapshot probe"):
                        evidence.client_probes(sample, profile)
        sample["snapshotProbe"] = text
        sample["orderedProbe"] += " changed"
        self.assertNotEqual(evidence.client_probes(sample, profile), ref)

    def test_query_facts(self):
        if "recall" not in self.capture:
            self.skipTest("requires the grouped reader")
        source = replay.render(self.program, "queries")
        contract = replay.CONTRACTS["queries"]
        negatives = dict(replay.negative_programs(contract, source, self.program))
        for role in queries.EXPECTED:
            changed = {**self.program, "queries": queries.RULE.alternate(role)}
            self.assertEqual(replay.render(changed, "queries"), negatives["queries_" + role])
            changed["queries"][role] = "unverified"
            with self.assertRaisesRegex(ValueError, "unknown Queries.decide"):
                replay.render(changed, "queries")
            damaged = deepcopy(self.capture)
            del damaged["tests"]["recall"]["queries_" + role]
            with self.assertRaisesRegex(ValueError, "missing Queries.decide"):
                recall.check_evidence(damaged)
        for dep in ("Dune__exe__Recall", "Dune__exe__Verified", "Aurox__First",
                    "Aurox__Snapshot", "Aurox__Parallel"):
            damaged = deepcopy(self.capture)
            damaged["recall"]["queries"]["interfaces"][dep] = "0" * 64
            with self.assertRaisesRegex(ValueError, "inconsistent recall import"):
                recall.check_evidence(damaged)
        changed = deepcopy(self.capture["recall"]["queries"])
        changed["queries"]["search"]["events"].clear()
        with self.assertRaisesRegex(ValueError, "prepare a batch"):
            queries.decode(changed)

    def test_ranked_operands(self):
        if "recall" not in self.capture:
            self.skipTest("requires the ranked reader")
        source = replay.render(self.program, "ranked")
        contract = replay.CONTRACTS["ranked"]
        negatives = dict(replay.negative_programs(contract, source, self.program))
        for role in ranked.EXPECTED:
            mutated = {**self.program, "ranked": ranked.RULE.alternate(role)}
            self.assertEqual(replay.render(mutated, "ranked"), negatives["ranked_" + role])
            mutated["ranked"][role] = "skipPayload\nforged = refl"
            with self.assertRaisesRegex(ValueError, "unknown Ranked.choose"):
                replay.render(mutated, "ranked")
        for dep in ("Aurox__First", "Dune__exe__Recall"):
            changed = deepcopy(self.capture)
            changed["recall"]["ranked"]["interfaces"][dep] = "0" * 64
            with self.assertRaisesRegex(ValueError, "inconsistent recall import"):
                recall.check_evidence(changed)
        changed = deepcopy(self.capture["recall"]["ranked"])
        changed["ranked"]["search"]["events"].clear()
        with self.assertRaisesRegex(ValueError, "First.select"):
            ranked.decode(changed)
        summary = cli.explain("Ranked.search", "vox", True)
        self.assertEqual(set(summary["claims"]), set(summary["statements"]))
        self.assertIn("no_payload", summary["claims"])
        with self.assertRaisesRegex(ValueError, "unknown contract"):
            cli.explain("Ranked.search", "aurox", True)

    def test_recall_evidence(self):
        if "recall" not in self.capture:
            self.skipTest("requires the TypeSec example")
        recall.check_evidence(self.capture)
        with self.assertRaisesRegex(ValueError, "recall probe"):
            recall.check_evidence({**self.capture, "recallProbe": "passed"})
        changed = deepcopy(self.capture)
        changed["recall"]["origin"]["revision"] = "future"
        with self.assertRaisesRegex(ValueError, "TypeSec source"):
            recall.check_evidence(changed)
        errors = self.capture["tests"]["recall"]
        for name in errors:
            with self.subTest(name=name), self.assertRaises(ValueError):
                recall.check_rejections({**errors, name: "unrelated failure"})

    def test_explain_scope(self):
        report = cli.explain("Aurox.First.select", "aurox", True)
        self.assertIn("visit_minimal", report["statements"])
        self.assertIn("direct_prefix", report["statements"])
        claims = cli.explain("search_hidden", "aurox", True)["statements"]
        self.assertEqual(set(claims), {"search_hidden"})
        with self.assertRaisesRegex(ValueError, "unknown contract"):
            cli.explain("pooled_recall", "aurox", True)
        for binding in ("TypeSec.Verified.labels", "TypeSec.Verified.verdict",
                        "TypeSec.Verified.disclosure", "Recall.decide", "Recall.search"):
            report = cli.explain(binding, "vox", True)
            self.assertEqual(report["binding"], binding)
            self.assertEqual(set(report["claims"]), set(report["statements"]))
            self.assertTrue(all(c in replay.CONTRACTS["recall"].claims for c in report["claims"]))

    def test_finite_matches(self):
        if "recall" not in self.capture:
            self.skipTest("requires the TypeSec example")
        policy = self.capture["recall"]["policy"]
        for name in tables.DOMAINS:
            changed = deepcopy(policy)
            rows = changed["tables"][name]["rows"]
            rows[0], rows[1] = rows[1], rows[0]
            with self.assertRaisesRegex(ValueError, "inputs"):
                tables.decode(changed)
            for bad in ([], ["true\nextra = refl"], [True], ["Unreviewed"]):
                p = deepcopy(self.model["program"])
                p["tables"][name][0] = bad
                with self.subTest(name=name, bad=bad), self.assertRaises(ValueError):
                    replay.render(p, "recall")
            p = deepcopy(self.model["program"])
            p["tables"][name].pop()
            with self.assertRaises(ValueError):
                replay.render(p, "recall")

    def test_edit_changes_only_the_captured_equation(self):
        if "recall" not in self.capture:
            self.skipTest("requires the TypeSec example")
        source = replay.render(self.program, "recall")
        for claim, name, args, before, after in tables.CHANGES:
            changed = deepcopy(self.capture)
            rows = changed["recall"]["policy"]["tables"][name]["rows"]
            row, = [row for row in rows if row["inputs"] == list(args)]
            self.assertEqual(row["outputs"], list(before))
            row["outputs"] = list(after)
            actual = replay.render(model.program(changed), "recall")
            mutants = dict(replay.negative_programs(replay.CONTRACTS["recall"], source, self.program))
            self.assertNotEqual(actual, source)
            self.assertEqual(mutants[claim], actual)
            with self.assertRaisesRegex(ValueError, "contract mismatch"):
                replay.checked_source("recall", self.program, actual)

    def test_decision_vocabulary(self):
        if "recall" not in self.capture:
            self.skipTest("requires the TypeSec example")
        for mutate in (
            lambda d: d.update(extra=[]),
            lambda d: d.update(facts="valid"),
            lambda d: d["facts"].pop(),
            lambda d: d["levels"].append("ceiling"),
            lambda d: d.update(report=[True]),
            lambda d: d.update(report=["false\nunchecked = refl"]),
            lambda d: d["gates"][0]["patterns"].append("Reveal"),
            lambda d: d["replies"][1]["patterns"].pop(),
            lambda d: d["replies"][1]["patterns"].append("Reveal"),
            lambda d: d["replies"][0].update(action="giveId\nextra = refl"),
            lambda d: d["gates"][0].update(action="checkAccess"),
        ):
            p = deepcopy(self.model["program"])
            mutate(p["operands"])
            with self.assertRaises(ValueError):
                replay.render(p, "recall")

    def test_decision_mutations(self):
        if "recall" not in self.capture:
            self.skipTest("requires the TypeSec example")
        source = replay.render(self.program, "recall")
        mutants = dict(replay.negative_programs(replay.CONTRACTS["recall"], source, self.program))
        for claim in operands.CORE_CHANGES:
            p = dict(self.program, operands=operands.changed(self.program["operands"], claim))
            changed = replay.render(p, "recall")
            self.assertEqual(changed, mutants[claim])
            diffs = sum(a != b for a, b in zip(source.splitlines(), changed.splitlines(), strict=True))
            self.assertEqual(diffs, 1)
            with self.assertRaisesRegex(ValueError, "contract mismatch"):
                replay.checked_source("recall", self.program, changed)
        with self.assertRaisesRegex(ValueError, "kernel rejection"):
            policy.audit_antt("----- Vox kernel replay -----\nrejected hole\nrejected axiom\n",
                              operands.CORE_CHANGES, [])

    def test_sites(self):
        if "pool" not in self.capture:
            self.skipTest("no pool in arithmetic-only capture")
        changed = deepcopy(self.capture)
        events = changed["pool"]["dispatcher"]["events"]
        events[0]["op"] = "waitTask ∷ []"
        with self.assertRaisesRegex(ValueError, "unknown PoolOp"):
            model.program(changed)
        events.pop(0)
        other = replay.render(model.program(changed), "pool")
        with self.assertRaisesRegex(ValueError, "contract mismatch"):
            replay.checked_source("pool", self.program, other)

    def test_assumptions(self):
        for name in ["sorryAx", "unchecked"]:
            with self.assertRaisesRegex(ValueError, "unexpected axioms"):
                replay.audit_lean(f"'Vox.count_ok' depends on axioms: [{name}]")

    @unittest.skipIf(os.environ.get("VOX_CHECK_SCOPE") == "aurox", "AnTT-only client")
    def test_lean_admissions(self):
        pin = Path("lean-toolchain").read_text().strip()
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "Bad.lean"
            p.write_text("namespace Vox\naxiom forged : False\n"
                         "theorem count_ok : False := forged\n"
                         "theorem range_ok : False := by sorry\n"
                         "set_option pp.fullNames true\n#print axioms count_ok\n#print axioms range_ok\nend Vox\n")
            output = subprocess.check_output(["lean", "-j", "1", p.name], text=True, cwd=d,
                                             env=dict(os.environ, ELAN_TOOLCHAIN=pin, LEAN_PATH=d))
            for claim, name in (("count_ok", "Vox.forged"), ("range_ok", "sorryAx")):
                report = next(s for s in output.splitlines() if f"'Vox.{claim}'" in s)
                self.assertIn(name, report)
                with self.assertRaisesRegex(ValueError, "unexpected axioms"):
                    replay.audit_lean(report)

    def test_review(self):
        changed = policy.proof_inputs()
        changed["vox/check.antt.in"] = "changed"
        with patch.object(policy, "proof_inputs", return_value=changed), \
             self.assertRaisesRegex(ValueError, "unreviewed proof"):
            replay.validate(self.capture, self.model)
        for backend, expected in policy.reviewed()["statements"].items():
            with self.assertRaisesRegex(ValueError, "unreviewed .* statement count_ok"):
                policy.exact(backend, expected, dict(expected, count_ok="True"))

    @unittest.skipIf(os.environ.get("VOX_CHECK_SCOPE") == "aurox", "AnTT-only client")
    def test_remaining_goal(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            with self.assertRaises(diagnostics.Issue) as caught:
                replay.lean(root, b"theorem test (n : Nat) : n = 0 := by skip\n", 1)
            issue = caught.exception
            self.assertEqual((issue.code, issue.span[0][0]), ("V302", 1))
            self.assertIn("n : Nat", issue.detail["goal"])
            self.assertIn("⊢ n = 0", issue.detail["goal"])
            self.assertNotIn("inputs", issue.detail)

    def test_negative_control_is_not_a_failed_proof(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            (root / "Lib.antt").write_text("ok = Bit\n")
            header = "----- Vox elaboration -----\n"
            error = "src/Lib.antt:1:6: TypeMismatch: expected Bit"
            issue = diagnostics.proof(root, header + error)
            self.assertEqual(issue.span, [[1, 5], [1, 6]])
            done = header + "----- Vox elaborated -----\n"
            self.assertIsNone(diagnostics.proof(root, done + error))
            self.assertIsNone(diagnostics.proof(root, header + "out of memory"))

    def test_timeout(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp)
            current = out / "latest.json"
            current.write_bytes(b"previous")
            with self.assertRaisesRegex(TimeoutError, "no publication"):
                check.check(out, 1, timeout=0.001)
            self.assertEqual(current.read_bytes(), b"previous")
            self.assertFalse((out / "evidence").exists())

    def test_interrupt(self):
        with patch.object(replay, "lean", side_effect=TimeoutError), \
             patch.object(replay, "publish") as published:
            with self.assertRaises(TimeoutError):
                replay.replay("lean", 1)
            published.assert_not_called()


if __name__ == "__main__":
    unittest.main()
