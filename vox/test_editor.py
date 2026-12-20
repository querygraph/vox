"""Exercise the editor with the just-built interfaces, independent of a warm cache."""
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from capture import OUT
import diagnostics
import editor
import examples
import lsp
import module_build
import module_diagnostic
import units
import ranked
import queries
import snapshot
import batch
import workspace


class ModuleBuffers(unittest.TestCase):
    def test_signature_and_unsaved_edits(self):
        incoming, outgoing = io.BytesIO(), io.BytesIO()
        unsafe = "let step i = (* 🦬 *) i + 1"
        corrected = "let step i = if i < max_int then i + 1 else i"
        with tempfile.TemporaryDirectory(prefix="vox-open-") as tmp:
            root = Path(tmp).resolve()
            ml = (root / "walk.ml").as_uri()
            api = ml + "i"

            def send(method, uri, version=None, text=None):
                doc = dict(uri=uri, version=version)
                params = dict(textDocument=doc)
                if method == "didOpen":
                    doc["text"] = text
                if method == "didChange":
                    params["contentChanges"] = [dict(text=text)]
                lsp.write(incoming, method="textDocument/" + method, params=params)

            lsp.write(incoming, id=1, method="initialize", params={})
            send("didOpen", (root.parent / "outside.ml").as_uri(), 1, unsafe)
            send("didOpen", ml, 1, unsafe)
            send("didChange", ml, 2, corrected)
            send("didChange", ml, 1, unsafe)
            send("didOpen", api, 1, "val step : int -> int [@@vox.typo]")
            send("didChange", api, 2, "val step : int -> int")
            send("didClose", api)
            proof = (root / "walk.antt").as_uri()
            send("didOpen", proof, 1, "proof_step : Code.Goal_step\nproof_step = ?")
            send("didChange", ml, 3, unsafe)
            send("didChange", proof, 2, "")
            send("didClose", proof)
            send("didChange", ml, 4, "let fits n i len = i >= 0 && len >= 0 && i + len <= n")
            send("didChange", ml, 5, "let fits n i len = 0 <= i && i <= n && len >= 0 && len <= n - i")
            send("didChange", ml, 6, "let get a s i = let n = Iarray.length a in "
                 "if s >= 0 && s <= n && i >= 0 && i <= n - s then Iarray.get a (s + i) else 0")
            send("didChange", ml, 7, "let positive x y = y < 0 || (x + y [@vox.wrap]) >= x [@@vox.check]")
            send("didChange", ml, 8, "let bad x = -x")
            send("didChange", ml, 9, "let full = function [] -> true | _ :: _ -> true [@@vox.check]")
            send("didOpen", proof, 1, "proof_full : Code.Goal_full\nproof_full A xs = ?")
            send("didChange", proof, 2, "")
            send("didClose", proof)
            send("didClose", ml)
            lsp.write(incoming, id=2, method="shutdown")
            lsp.write(incoming, method="exit")
            incoming.seek(0)
            with patch.object(module_build, "reader", wraps=module_build.reader) as reader, \
                 patch.object(module_diagnostic, "replay") as run:
                self.assertEqual(lsp.serve(incoming, outgoing, origin=root), 0)
                reader.assert_called_once()
                run.assert_not_called()
            self.assertEqual(list(root.iterdir()), [])

        outgoing.seek(0)
        self.assertEqual(lsp.read(outgoing)["id"], 1)

        def result(uri, version, codes):
            record = lsp.read(outgoing)["params"]
            self.assertEqual((record["uri"], record["version"]), (uri, version))
            self.assertEqual([d["code"] for d in record["diagnostics"]], codes)
            return record["diagnostics"]

        d, = result(ml, 1, ["V110"])
        self.assertEqual(d["range"]["start"]["character"], len(unsafe[:-5].encode("utf-16-le")) // 2)
        self.assertNotIn("native", d["data"])
        result(ml, 2, [])
        result(api, 1, ["V201"])
        result(ml, 2, ["V201"])
        result(api, 2, [])
        result(ml, 2, [])
        result(api, 2, [])
        result(ml, 2, [])  # Closing the interface rechecks the implementation.
        note, = result(ml, 2, ["V303"])
        self.assertEqual(note["severity"], 3)
        result(ml, 3, ["V110"])  # A declaration cannot hide a counterexample.
        result(ml, 3, ["V110"])
        result(proof, 2, [])
        result(ml, 3, ["V110"])
        guard, = result(ml, 4, ["V110"])
        self.assertEqual(guard["data"]["fault"]["operator"], "+")
        result(ml, 5, [])
        lookup, = result(ml, 6, ["V110"])
        self.assertEqual(lookup["data"]["fault"]["kind"], "bounds")
        wrapped, = result(ml, 7, ["V110"])
        self.assertEqual(wrapped["data"]["fault"]["kind"], "property")
        negation, = result(ml, 8, ["V110"])
        self.assertEqual(negation["data"]["fault"]["operator"], "~-")
        result(ml, 9, [])
        hint, = result(ml, 9, ["V303"])
        self.assertEqual((hint["severity"], hint["data"]["goal"]), (3, "Code.Goal_full"))
        result(ml, 9, [])
        result(proof, 2, [])
        result(ml, 9, [])
        result(ml, 9, [])  # Closing the implementation clears it.
        self.assertEqual(lsp.read(outgoing)["id"], 2)
        self.assertIsNone(lsp.read(outgoing))


class EmptyWorkspace(unittest.TestCase):
    def test_open_without_a_previous_check(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(workspace, "OUT", Path(tmp)):
            # No native evidence exists. A single editor build has to
            # serve every supported file, including inferred interfaces.
            with patch.object(workspace, "build_targets", wraps=workspace.build_targets) as build:
                for source in editor.RULES:
                    with self.subTest(source=source):
                        self.assertIsNone(editor.diagnose(source)[1])
                build.assert_called_once()
            self.assertFalse((Path(tmp) / "latest.json").exists())


class Diagnostics(unittest.TestCase):
    def setUp(self):
        self.file = units.PARALLEL.source
        self.text = self.file.read_text()
        ws = workspace.Workspace(Path.cwd(), OUT / "native")
        using = patch.object(workspace, "published", return_value=ws)
        using.start()
        self.addCleanup(using.stop)

    def test_valid(self):
        for source, (unit, _) in editor.RULES.items():
            if source.suffix == ".ml" and not (OUT / "native" / unit.file(".cmt")).exists():
                self.assertEqual(source, units.STREAM.source)
                continue
            with self.subTest(source=source):
                self.assertIsNone(editor.diagnose(source)[1])

    def test_editor_reuses_only_passing_examples(self):
        session = workspace.Buffers()
        def check(text):
            return editor.diagnose(self.file, text=text, buffers=session)[1]
        broken = examples.apply(self.file, self.text, "overflow")
        with patch.object(editor.model, "counterexample",
                          wraps=editor.model.counterexample) as evaluate:
            self.assertIsNone(check(self.text))
            self.assertEqual(check(broken).code, "V101")
            self.assertEqual(check(broken).code, "V101")
            self.assertIsNone(check(self.text))
            self.assertEqual(evaluate.call_count, 3)
            self.assertEqual(check(examples.apply(self.file, self.text, "tail")).code, "V102")
            self.assertIsNone(check("\n" + self.text))
            self.assertEqual(evaluate.call_count, 5)

    def test_examples(self):
        for name, operation in [("overflow", "add"), ("underflow", "sub"), ("tail", None)]:
            text, issue = editor.diagnose(self.file, example=name)
            self.assertEqual(issue.category, "program")
            self.assertEqual(issue.detail.get("operation"), operation)
            if name == "overflow":
                (line, col), (_, end) = issue.span
                self.assertEqual(text.splitlines()[line - 1][col:end], "n + grain")
                self.assertEqual(issue.detail["inputs"]["n"], 2)
                large = issue.lsp(text)["data"]["inputs"]["grain"]
                self.assertEqual(int(large), 2**(issue.detail["intBits"] - 1) - 1)

    def test_first_decision(self):
        source = units.FIRST.source
        for role, (old, new) in examples.FIRST_EDITS.items():
            with self.subTest(role=role):
                text, issue = editor.diagnose(source, example="first-" + role)
                self.assertEqual((issue.code, issue.detail["role"]), ("V105", role))
                self.assertNotEqual(issue.detail["actual"], issue.detail["expected"])
                (i, a), (j, b) = issue.span
                self.assertEqual(i, j)
                self.assertIn(text.splitlines()[i - 1][a:b], new)
        good = source.read_text()
        self.assertIsNone(editor.diagnose(source, text=good.replace("pending", "rest"))[1])
        _, issue = editor.diagnose(source, text=good.replace("match pending", "match List.rev pending"))
        self.assertEqual(issue.code, "V201")

    def test_limit_before_suppression(self):
        source = units.ORDERED.source
        text = source.read_text().replace("Iarray.length rows", "min limit (Iarray.length rows)")
        _, issue = editor.diagnose(source, text=text)
        self.assertEqual(issue.category, "unsupported")
        self.assertIn("rowCount", issue.message)

    def test_skipping_an_error_after_the_limit(self):
        source = units.ORDERED.source
        text = source.read_text().replace(
            "try decide i", "try if !kept = size then None else decide i")
        _, issue = editor.diagnose(source, text=text)
        self.assertEqual(issue.category, "unsupported")
        self.assertIn("tryRow", issue.message)
        line, _ = issue.span[0]
        self.assertIn("!kept = size", text.splitlines()[line - 1])

    @unittest.skipUnless(units.RECALL.source in editor.RULES, "requires the TypeSec example")
    def test_recall_policy_and_callback(self):
        source = units.VERIFIED.source
        wrong = source.read_text().replace("false, false -> Suppress", "false, false -> Redact")
        _, issue = editor.diagnose(source, text=wrong)
        self.assertEqual((issue.code, issue.detail["function"]), ("V103", "disclosure"))
        self.assertEqual(issue.detail["inputs"], ["false", "false"])
        self.assertEqual(issue.detail["expected"], ["Suppress"])
        self.assertEqual(issue.detail["actual"], ["Redact"])
        (line, col), (_, end) = issue.span
        self.assertEqual(wrong.splitlines()[line - 1][col:end], "Redact")
        self.assertEqual(issue.lsp(wrong)["data"]["actual"], ["Redact"])
        client = units.RECALL.source
        bad = client.read_text().replace("disclosure within false", "disclosure within true")
        _, issue = editor.diagnose(client, text=bad)
        self.assertEqual((issue.code, issue.category), ("V104", "counterexample"))
        self.assertEqual(issue.detail, dict(role="disclosure", inputs=dict(level="Internal", ceiling="Public"),
                                            expected="Suppress", actual="Redact"))
        (line, col), (_, end) = issue.span
        self.assertEqual(bad.splitlines()[line - 1][col:end], "true")
        self.assertEqual(issue.lsp(bad)["data"]["actual"], "Redact")
        bad = client.read_text().replace("r.inside r.unrestricted", "r.unrestricted r.inside")
        _, issue = editor.diagnose(client, text=bad)
        self.assertEqual(issue.code, "V104")
        self.assertEqual(issue.detail["expected"], "Outside")
        self.assertEqual(issue.detail["actual"], "Quarantined")
        (line, col), (_, end) = issue.span
        self.assertEqual(bad.splitlines()[line - 1][col:end], "r.unrestricted")

    @unittest.skipUnless(units.RECALL.source in editor.RULES, "requires the TypeSec example")
    def test_recall_alternatives(self):
        source = units.RECALL.source
        text = source.read_text()
        good = text.replace("Outside | Quarantined", "Quarantined | Outside")
        good = good.replace("let decide ceiling r =", "let decide ceiling candidate =")
        good = good.replace(" r.", " candidate.")
        self.assertIsNone(editor.diagnose(source, text=good)[1])
        bad = text.replace("| Reveal ->", "| Redact ->").replace("Suppress | Redact", "Suppress | Reveal")
        _, issue = editor.diagnose(source, text=bad)
        self.assertEqual(issue.code, "V104")
        self.assertEqual(issue.detail["inputs"], {"constructor": "Redact"})
        self.assertEqual((issue.detail["actual"], issue.detail["expected"]), ("giveId", "omitId"))
        (line, col), (_, end) = issue.span
        self.assertEqual(bad.splitlines()[line - 1][col:end], "Redact")
        duplicate = text.replace("Suppress | Redact", "Suppress | Redact | Suppress")
        _, issue = editor.diagnose(source, text=duplicate)
        self.assertEqual((issue.code, issue.category), ("V201", "unsupported"))

    @unittest.skipUnless(units.RANKED.source in editor.RULES, "requires the ranked reader")
    def test_ranked_payload(self):
        source = units.RANKED.source
        original = source.read_text()
        self.assertIsNone(editor.diagnose(source, text=original.replace("facts", "candidate"))[1])
        for role, (before, after) in ranked.EDITS.items():
            _, issue = editor.diagnose(source, text=original.replace(before, after))
            self.assertEqual((issue.code, issue.detail["role"]), ("V106", role))
            self.assertNotEqual(issue.detail["expected"], issue.detail["actual"])
        for before, after, _ in ranked.DENIED.values():
            _, issue = editor.diagnose(source, text=original.replace(before, after))
            self.assertEqual(issue.code, "V201")

    @unittest.skipUnless(units.QUERIES.source in editor.RULES, "requires the grouped reader")
    def test_queries(self):
        source = units.QUERIES.source
        original = source.read_text()
        for role, (before, after) in queries.EDITS.items():
            _, issue = editor.diagnose(source, text=original.replace(before, after))
            self.assertEqual((issue.code, issue.detail["role"]), ("V109", role))
        for before, after, reason in queries.DENIED.values():
            _, issue = editor.diagnose(source, text=original.replace(before, after))
            self.assertEqual(issue.code, "V201")
            self.assertIn(reason, issue.message)

    def test_batch_edits(self):
        source = units.FIRST.source
        for role, (before, after) in batch.EDITS.items():
            _, issue = editor.diagnose(source, text=source.read_text().replace(before, after))
            self.assertEqual((issue.code, issue.detail["role"]), ("V108", role))
        for name, (before, after, reason) in batch.DENIED.items():
            with self.subTest(name=name):
                _, issue = editor.diagnose(source, text=source.read_text().replace(before, after))
                self.assertEqual(issue.code, "V201")
                self.assertIn(reason, issue.message)

    def test_snapshot_edits(self):
        source = units.SNAPSHOT.source
        for role, (before, after) in snapshot.EDITS.items():
            _, issue = editor.diagnose(source, text=source.read_text().replace(before, after))
            self.assertEqual((issue.code, issue.detail["role"]), ("V107", role))
        for source, changes in [(source, snapshot.DENIED), (units.VIEW_API.source, snapshot.INTERFACE)]:
            for name, (before, after, reason) in changes.items():
                with self.subTest(name=name):
                    _, issue = editor.diagnose(source, text=source.read_text().replace(before, after))
                    self.assertEqual(issue.code, "V201")
                    self.assertIn(reason, issue.message)

    def test_omitted_optional(self):
        source = units.ORDERED.source
        text = source.read_text().replace("Parallel.init ?pool", "Parallel.init")
        _, issue = editor.diagnose(source, text=text)
        self.assertIn("decideRows", issue.message)
        line, col = issue.span[0]
        self.assertEqual(text.splitlines()[line - 1][col:col+13], "Parallel.init")

    def test_different_failures(self):
        source = units.HISTOGRAM.source
        text = source.read_text()
        _, issue = editor.diagnose(source, text=text.replace("byte (i + 3)", "byte (i + 4)"))
        self.assertEqual(issue.category, "unsupported")
        self.assertIn("visitFour", issue.message)
        _, syntax = editor.diagnose(source, text="let broken =")
        self.assertEqual(syntax.category, "typing")
        self.assertNotIn("inputs", syntax.detail)
        _, outside = editor.diagnose(self.file, text=self.text.replace("then 0 else", "then -1 else"))
        self.assertEqual(outside.code, "V201")
        self.assertNotIn("inputs", outside.detail)
        with self.assertRaises(diagnostics.Issue):
            editor.diagnose(Path("unmapped.ml"))

    def test_dependency_location(self):
        other = diagnostics.Issue("aurox/scheduler.mli", [[10, 5], [10, 8]], "V202",
                                  "typing", "broken signature")
        with patch.object(workspace, "retype", side_effect=other):
            _, issue = editor.diagnose(units.SCHEDULER.source)
        self.assertEqual(issue.span, diagnostics.START)
        self.assertEqual(issue.detail["dependency"]["span"], other.span)

    def test_dependency_changes(self):
        original = {"lib/parallel.ml": "old", "aurox/parallel.ml": "old", "x.mli": "interface"}
        changed = dict(original, **{"lib/parallel.ml": "new", "aurox/parallel.ml": "new"})
        self.assertTrue(workspace.same_dependencies(original, changed, self.file))
        changed["x.mli"] = "changed"
        self.assertFalse(workspace.same_dependencies(original, changed, self.file))

    def test_lsp(self):
        incoming, outgoing = io.BytesIO(), io.BytesIO()
        uri = self.file.resolve().as_uri()
        dirty = examples.apply(self.file, self.text, "overflow").replace(
            "else (n +", "else (* 🦬 *) (n +")
        lsp.write(incoming, id=1, method="initialize", params={})
        lsp.write(incoming, method="textDocument/didOpen",
                  params=dict(textDocument=dict(uri=uri, version=1, text=dirty)))
        for version, text in [(2, self.text), (1, dirty)]:
            lsp.write(incoming, method="textDocument/didChange",
                      params=dict(textDocument=dict(uri=uri, version=version),
                                  contentChanges=[dict(text=text)]))
        lsp.write(incoming, id=2, method="shutdown")
        lsp.write(incoming, method="exit")
        incoming.seek(0)
        self.assertEqual(lsp.serve(incoming, outgoing), 0)
        outgoing.seek(0)
        self.assertEqual(lsp.read(outgoing)["id"], 1)
        first = lsp.read(outgoing)["params"]
        self.assertEqual(first["version"], 1)
        issue, = first["diagnostics"]
        start = issue["range"]["start"]
        prefix = dirty.splitlines()[start["line"]].split("n + grain")[0]
        self.assertEqual(start["character"], len(prefix.encode("utf-16-le")) // 2)
        self.assertEqual(issue["code"], "V101")
        fixed = lsp.read(outgoing)["params"]
        self.assertEqual((fixed["version"], fixed["diagnostics"]), (2, []))
        self.assertEqual(lsp.read(outgoing)["id"], 2)
        self.assertIsNone(lsp.read(outgoing))


if __name__ == "__main__":
    unittest.main()
