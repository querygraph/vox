"""Report source ownership only after replaying or auditing the actual claims."""
from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

import capture
import cli
import file_check
import module_project
from test_programs import Capture


class Guidance(unittest.TestCase):
    def test_short_array_and_sparse_array(self):
        import machine_example
        target = dict(minimum=-16, maximum=15)
        arg = dict(length=2, default=0, cells=[dict(index=1, value=1)])
        self.assertEqual(machine_example.show(arg, target), "[: 0; 1 :]")
        self.assertEqual(machine_example.show(dict(length=0, default=False, cells=[]), target), "[: :]")
        option = dict(length=1, cells=[], default=dict(tag="Some", value=15))
        self.assertEqual(machine_example.show(option, target), "[: Some (max_int) :]")
        large = dict(arg, length=10**15)
        self.assertEqual(machine_example.show(large, target),
                         "iarray(length 1000000000000000, default 0, 1 = 1)")

    def test_explain_failure(self):
        import shlex
        root = Path("/a working directory")
        client = Path("my files") / "queue.ml"
        provider = Path("-provider's files") / "read.ml"

        def tip(code, source="queue.ml"):
            return file_check.next_step(SimpleNamespace(code=code, path=source),
                                        root / client, [root / provider], root)
        command = ["vox", "diagnose", "--module", str(client), "--using", "./" + str(provider), "--run"]
        self.assertEqual(shlex.split(tip("V110").splitlines()[-1]), command)
        self.assertIn("counterexample", tip("V110"))
        self.assertNotIn("counterexample", tip("V302"))
        self.assertNotIn("--run", tip("V302", "queue.antt"))
        self.assertNotIn("--run", tip("V110", "read.ml"))
        self.assertIn("inconclusive", tip("V402"))
        self.assertNotIn("--run", tip("V201"))
        self.assertIsNone(tip("V501"))


class Report(Capture):
    def example(self, folder, proof):
        fn = "let plain x = x\nlet always x = plain x || not x [@@vox.check]\n"
        native = dict(unit="Bits", declarations=self.inspect(fn))
        (folder / "native.json").write_text(json.dumps(native))
        (folder / "source").mkdir()
        law = folder / "source/bits.antt"
        law.write_bytes(proof)
        return dict(directory=str(folder), capture=capture.identity(native),
                    sources={"source/bits.antt": capture.digest(proof)},
                    claims=["proof_always"], targets={"proof_always": "always"})

    def test_authorship(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            result = self.example(folder, b"\nproof_always : Code.Goal_always\n")
            files = file_check.files(module_project.Project(Path("bits.ml")), result)
            plain, prop = files[0]["functions"]
            self.assertEqual(plain["claims"], [])
            item, = prop["claims"]
            self.assertEqual(item["origin"], "companion")
            self.assertEqual(item["file"], "bits.antt")
            self.assertEqual(item["span"][0][0], 2)
            text = StringIO()
            with redirect_stdout(text):
                file_check.show(dict(evidence=result, files=files, reused=True))
            self.assertIn("plain  no direct claim", text.getvalue())
            self.assertIn("exact goal proof_always in bits.antt:2", text.getvalue())
            self.assertIn("Reused local evidence", text.getvalue())
            (folder / "source/bits.antt").write_bytes(b"")
            with self.assertRaisesRegex(ValueError, "changed proof"):
                file_check.files(module_project.Project(Path("bits.ml")), result)

    def test_unknown_or_changed(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            result = self.example(folder, b"")
            with self.assertRaisesRegex(ValueError, "missing source"):
                file_check.files(module_project.Project(Path("bits.ml")), result)
            result["targets"]["proof_always"] = "plain"
            with self.assertRaisesRegex(ValueError, "unrecognized proof"):
                file_check.files(module_project.Project(Path("bits.ml")), result)
            (folder / "native.json").write_bytes(b"{}")
            with self.assertRaisesRegex(ValueError, "changed native"):
                file_check.files(module_project.Project(Path("bits.ml")), result)

    def test_offline_verify_without_a_file(self):
        args = SimpleNamespace(command="verify", module=None, project=None, id="invalid")
        with self.assertRaisesRegex(ValueError, "invalid evidence ID"):
            cli.execute(args, "vox")

    def test_target_summary(self):
        auto = dict(kind="safe", origin="generated")
        hand = dict(kind="proof", origin="companion")
        law = dict(kind="law", origin="companion")
        library = dict(file="lib.ml", role="provider", functions=[
            dict(name="seal", claims=[law])])
        client = dict(file="row.ml", role="client", functions=[
            dict(name="copy", claims=[hand, law]),
            dict(name="fits", claims=[auto]), dict(name="helper", claims=[])])
        left = dict(files=[library, client], reused=True, key="a")
        right = dict(files=[library, dict(client, file="other.ml")], reused=False, key="b")
        lib = dict(files=[dict(library, role="client")], reused=True, key="c")
        result = file_check.summary([left, right, lib])
        self.assertEqual(result["counts"], dict(functions=7, direct=5, generated=2, proofs=2, laws=3))
        self.assertEqual([t["key"] for t in result["targets"]], ["a", "b", "c"])
        self.assertEqual(result["targets"][0]["without"], ["helper"])
        self.assertEqual(result["targets"][1]["using"], ["lib.ml"])
        self.assertNotIn("using", result["targets"][2])
        text = StringIO()
        with redirect_stdout(text):
            file_check.show_summary(result)
        for expected in ("No direct claim for helper", "5 of 7", "other.ml using lib.ml (built)",
                         "row.ml using lib.ml (reused)", "Omit --summary"):
            self.assertIn(expected, text.getvalue())

    def test_subjects(self):
        for key, target, role in [
            ("Code.check_ok", "ok", "client"),
            ("Provider.proof_ok", "ok", "provider"),
            ("Link.Provider.law_ok", "Link.Provider.Code.ok", "provider"),
            ("Proof.law_ok", "Client.ok", "client"),
            ("Link.linked_ok", "Client.ok", "client"),
        ]:
            self.assertEqual(file_check.subject(key, target), (role, "ok"))


if __name__ == "__main__":
    unittest.main()
