"""Project boundaries and unsaved dependency changes without running a prover."""
import io
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import capture
import lsp
import module_build
import module_diagnostic
import project_build
import project_manifest as config
import project_store as store
import replay

CLIENTS = [{"file": f, "using": "bits.ml"} for f in ("wave.ml", "push.ml")]
LAYOUT = {"modules": [*CLIENTS, "limit.ml"]}


class Project(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="vox-plan-")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.files = {
            "bits.ml": "let flip x = not x",
            "bits.mli": "val flip : bool -> bool",
            "limit.ml": "let ok x = if x < max_int then x + 1 else x",
            "wave.ml": "let ok x = Bits.flip (Bits.flip x) = x [@@vox.check]",
            "push.ml": "let ok x = not (Bits.flip x) = x [@@vox.check]",
            config.FILE: json.dumps(LAYOUT),
        }
        for file, text in self.files.items():
            (self.root / file).write_text(text)
        self.plan = config.read(self.root)

    def test_job_budget(self):
        keys = {name: {"name": name} for name in ("one", "two", "three")}
        self.assertEqual(project_build.shares(keys, self.root, 4), {"one": 2, "two": 1, "three": 1})
        self.assertEqual(set(project_build.shares(keys, self.root, 2).values()), {1})
        for name in ("two", "three"):
            (self.root / capture.identity(keys[name])).mkdir()
        self.assertEqual(project_build.shares(keys, self.root, 4), {"one": 4})

    def test_manifest(self):
        invalid = [None, {}, [], ["x.ml", "x.ml"], ["x.ml", "X.ml"], ["/abs.ml"],
                   ["a/b.ml"], ["../demo.ml"], ["-o.ml"], ["item.mli"], ["a.ml\n"],
                   [True], [{"file": "a.ml"}], [{"file": "a.ml", "using": 7}],
                   [{"file": "a.ml", "using": "a.ml"}],
                   [{"file": "a.ml", "using": "b.ml", "extra": True}],
                   [{"file": "a.ml", "using": []}], [{"file": "a.ml", "using": ["b.ml", "b.ml"]}],
                   [{"file": "a.ml", "using": ["b.ml", "../c.ml"]}],
                   [*CLIENTS, {"file": "bits.ml", "using": "push.ml"}]]
        for obj in invalid:
            with self.subTest(obj=obj), self.assertRaises(ValueError):
                config.parse(self.root, json.dumps({"modules": obj}))
        for data in ['{"modules":["x.ml"], "modules":["y.ml"]}',
                     '{"modules":["x.ml"],"extra":"unknown"}']:
            with self.assertRaises(ValueError):
                config.parse(self.root, data)
        self.assertEqual([p.name for p in self.plan.targets], ["wave.ml", "push.ml", "limit.ml"])

    def test_graph(self):
        layout = [{"file": "shop.ml", "using": ["cart.ml", "tax.ml"]},
                  {"file": "cart.ml", "using": ["rate.ml"]}, {"file": "tax.ml", "using": "rate.ml"}]
        targets = config.parse(self.root, json.dumps({"modules": layout}))
        shop, cart, tax = targets.values()
        self.assertEqual([p.file.name for p in shop.closure], ["rate.ml", "cart.ml", "tax.ml"])
        self.assertIs(cart.uses[0], tax.uses[0])
        self.assertEqual([p.offered for p in (shop, cart, tax, cart.uses[0])], [False, True, True, True])
        layout.append({"file": "rate.ml", "using": "shop.ml"})
        with self.assertRaisesRegex(ValueError, "cycle.*shop.ml uses cart.ml, cart.ml uses rate.ml, rate.ml uses shop.ml$"):
            config.parse(self.root, json.dumps({"modules": layout}))

    def test_select(self):
        wave = config.select(self.root / "wave.ml", only="ok")
        self.assertEqual(([p.file.name for p in wave.uses], wave.only), (["bits.ml"], "ok"))
        self.assertTrue(config.select(self.root / "bits.ml").offered)
        self.assertFalse(config.select(self.root / "limit.ml").offered)
        with self.assertRaisesRegex(ValueError, "different libraries for wave.ml"):
            config.select(self.root / "wave.ml", [self.root / "limit.ml"])

    def test_changed_files(self):
        snapshot = self.plan.snapshot()
        self.assertEqual(snapshot["wave.ml"].keys(),
                         {"source/wave.ml", "source/bits.ml", "source/bits.mli"})
        (self.root / "bits.antt").write_text("changed")
        with self.assertRaisesRegex(ValueError, "changed project"):
            self.plan.validate(snapshot)
        (self.root / "limit.mli").symlink_to(self.root / "bits.mli")
        with self.assertRaisesRegex(ValueError, "regular file"):
            self.plan.snapshot()
        (self.root / "limit.mli").unlink()
        (self.root / config.FILE).write_text(self.files[config.FILE] + "\n")
        with self.assertRaisesRegex(ValueError, "changed project"):
            self.plan.validate(self.plan.snapshot())

    def test_links(self):
        for value in ("..", "folder/path", "../" + "d" * 61, "A" * 64, "", 7, None):
            with self.assertRaises(ValueError):
                store.identifier(value)
        (self.root / "_build").symlink_to(self.root)
        with self.assertRaisesRegex(ValueError, "unexpected link"):
            store.latest(self.root)

    def test_link_order(self):
        """The saved record lists modules by name. It must give the order of the build."""
        def entry(project):
            units = [p.file.stem for p in (*project.closure, project)]
            native = {unit + suffix: unit for unit in units for suffix in (".cmi", ".cmx", ".o")}
            proof = dict(claims=[], native=native, directory=self.root)
            return SimpleNamespace(project=project, key=dict(using={}, sources={}), proof=proof)

        entries = [entry(p) for p in self.plan.modules.values()]
        report, _ = store.describe(self.plan, 0, entries)
        self.assertEqual(report["link"], ["bits.cmx", "wave.cmx", "push.cmx", "limit.cmx"])
        saved = sorted(entries, key=lambda e: e.project.file.name)
        self.assertEqual(store.describe(self.plan, 0, saved)[0], report)

    def hint(self):
        # Only the source hints are read by the editor. These dummy
        # records cannot pass the independent offline project verifier.
        root = store.local(self.root)
        report = dict(format=store.FORMAT, manifest=self.plan.digest,
                      modules={k: dict(sources=v) for k, v in self.plan.snapshot().items()})
        dest = root / "projects" / capture.identity(report)
        dest.mkdir(parents=True)
        capture.publish(dest / store.RESULT, report)
        capture.publish(store.selection(self.root, root), dest.name)

    def test_unsaved_dependencies(self):
        self.hint()
        with tempfile.TemporaryDirectory(prefix="vox-tools-") as tmp, \
                patch.object(module_build, "reader", wraps=module_build.reader) as reader, \
                patch.object(replay, "kernel_run") as kernel, \
                patch.object(module_diagnostic, "replay") as run:
            docs = lsp.Documents(Path(tmp), self.root, io.BytesIO())

            def send(action, file, text=None, version=1):
                docs.writer = io.BytesIO()
                doc = dict(uri=(self.root / file).as_uri(), version=version)
                params = dict(textDocument=doc)
                if action == "didOpen":
                    doc["text"] = self.files[file] if text is None else text
                elif action == "didChange":
                    params["contentChanges"] = [dict(text=text)]
                docs.update("textDocument/" + action, params)
                docs.writer.seek(0)
                items = {}
                while (msg := lsp.read(docs.writer)) is not None:
                    event = msg["params"]
                    items[Path(event["uri"]).name] = event["diagnostics"]
                return items

            for file in ("wave.ml", "push.ml", "limit.ml"):
                self.assertEqual(send("didOpen", file), {file: []})
            edits = send("didOpen", "bits.ml", "let flip (x : bool) = x")
            self.assertNotIn("limit.ml", edits)
            for file in ("wave.ml", "push.ml"):
                item, = edits[file]
                self.assertEqual((item["code"], item["severity"]), ("V304", 2))
                self.assertEqual(item["data"]["changed"], ["bits.ml"])
            self.assertEqual(send("didChange", "bits.ml", self.files["bits.ml"], 2)["wave.ml"], [])
            # Check the in-memory signature even when the saved one works.
            issue, = send("didOpen", "bits.mli", "val flip : int -> int")["wave.ml"]
            self.assertEqual(issue["code"], "V202")
            self.assertEqual(issue["data"]["dependency"]["path"], "bits.mli")
            self.assertEqual(send("didClose", "bits.mli")["push.ml"], [])
            send("didClose", "bits.ml")
            # Even with the implementation closed, route a bad
            # provider signature to its own buffer and both clients.
            errors = send("didOpen", "bits.mli", "val flip : int -> int")
            for name in ("bits.mli", "wave.ml", "push.ml"):
                self.assertEqual(errors[name][0]["code"], "V202")
            self.assertEqual(send("didClose", "bits.mli")["wave.ml"], [])
            proof, = send("didOpen", "bits.antt", "-- edited")["push.ml"]
            self.assertEqual(proof["data"]["changed"], ["bits.antt"])
            self.assertEqual(send("didClose", "bits.antt")["wave.ml"], [])
            for v, (source, code) in enumerate([
                ("let apply a = ref a", "V201"),
                ("let f x = x + 1", "V110"),
                ("let f x = if 0 <= x && x <= 1 then x <> 1 - x else true [@@vox.check]", "V302"),
                ("let ok x = if x > min_int then x - 1 else x", "V304")], start=2):
                item, = send("didChange", "limit.ml", source, v)["limit.ml"]
                self.assertEqual(item["code"], code)
            self.assertEqual(send("didChange", "limit.ml", "let f x = x + 1", 3), {})
            self.assertEqual(reader.call_count, 1)
            kernel.assert_not_called()
            run.assert_not_called()
            for file, text in self.files.items():
                self.assertEqual((self.root / file).read_text(), text)


if __name__ == "__main__":
    unittest.main()
