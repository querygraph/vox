"""Exercise the editor setup checks and its optional progress protocol."""
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import diagnostics
import doctor
import editor_session
import policy


class EditorSetup(unittest.TestCase):
    def test_independent_checks_and_private_sources(self):
        paths = []

        def missing(root):
            self.assertIsInstance(root, Path)
            paths.append(root)
            (root / "setup.ml").write_text("broken")
            raise FileNotFoundError("ocamlopt.opt")

        def available(root):
            paths.append(root)
            self.assertFalse((root / "setup.ml").exists())
            return "ready"

        with patch.object(doctor, "compiler_probe", missing), patch.object(doctor, "proof_probe", available):
            checks = doctor.editor()
        self.assertEqual(checks["OxCaml"], dict(ok=False, detail="ocamlopt.opt"))
        self.assertEqual(checks["AnTT"], dict(ok=True, detail="ready"))
        self.assertEqual(len(paths), 2)
        self.assertTrue(all(not root.exists() for root in paths))

    def test_cannot_skip_the_kernel_audit(self):
        with tempfile.TemporaryDirectory() as temp, patch("replay.kernel_run", return_value=("", "")):
            with self.assertRaisesRegex(ValueError, "missing AnTT replay"):
                doctor.proof_probe(Path(temp))
            with patch.object(policy, "checked_claims", return_value=({"ready": "Other"}, {})):
                with self.assertRaisesRegex(ValueError, "unexpected statement"):
                    doctor.proof_probe(Path(temp))

    def test_timeout_text_is_printable(self):
        timeout = subprocess.TimeoutExpired("ocamlrun", 30, stderr=b"timed out")
        with patch.object(doctor, "compiler_probe", side_effect=timeout), \
                patch.object(doctor, "proof_probe", return_value="ready"):
            self.assertEqual(doctor.editor()["OxCaml"], dict(ok=False, detail="timed out"))

    def test_incomplete_installation(self):
        with patch.object(doctor, "compiler_probe", return_value="working"), \
                patch.object(doctor, "proof_probe", side_effect=RuntimeError("Start Docker")):
            checks = doctor.editor()
        self.assertEqual(checks["AnTT"], dict(ok=False, detail="Start Docker"))
        self.assertTrue(checks["OxCaml"]["ok"])


class EditorMessages(unittest.TestCase):
    def test_progress_is_optional_and_errors_finish_the_request(self):
        def check(project, *args, progress, readers):
            only = project.only
            if progress:
                progress("inputs")
            if only == "bad":
                raise ValueError("rejected")
            return {"proof": True, "only": only, "files": [{"unit": "Level", "functions": [{"name": only}]}]}

        with tempfile.TemporaryDirectory() as temp, patch("file_check.check", check), patch.dict(os.environ):
            root = Path(temp)
            (root / "level.ml").touch()
            lines = [json.dumps(dict(file="level.ml", jobs=2, only=name)) + "\n"
                     for name in ("bad", "good")]
            old, live = io.StringIO(), io.StringIO()
            editor_session.serve(root, lines, old)
            editor_session.serve(root, lines, live, progress=True)
            bad, good = map(json.loads, old.getvalue().splitlines())
            self.assertFalse(bad["proof"])
            self.assertTrue(good["proof"])
            self.assertEqual(good["only"], "good")
            self.assertEqual(list(map(json.loads, live.getvalue().splitlines())),
                             [{"phase": "inputs"}, bad, {"phase": "inputs"}, good])

    def test_a_public_rule_comes_with_its_proof(self):
        def report(**fn):
            return dict(proof=True, files=[dict(unit="A", functions=[dict(name="f", **fn)])])

        public = report(public=True, promise="ensures ok")
        issue = diagnostics.Issue("a.ml", diagnostics.START, "V306", "contract", "unsupported")
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ), \
                patch("file_check.check") as check, patch("reviews.compare") as compare:
            root = Path(temp).resolve()
            (root / "a.ml").touch()
            args = dict(file="a.ml", only="f", jobs=2)
            for wrong in (dict(review="A.f"), dict(provider="b.ml")):
                with self.assertRaises(ValueError):
                    editor_session.request({**args, **wrong}, root, None)
            check.assert_not_called()
            # A caller cannot see these rules, so nobody has to approve them.
            for hidden in (report(public=False, promise="ensures ok"), report(public=True, promise=None)):
                check.return_value = hidden
                self.assertNotIn("reviews", editor_session.request(args, root, None))
            compare.assert_not_called()
            library = report(public=True, promise="ensures small")
            check.return_value = dict(public, libraries=[library])
            compare.return_value = ["rule"]
            result = editor_session.request(args, root, None)
            self.assertEqual(result["reviews"], ["rule"])
            self.assertEqual(compare.call_args.args[0], {"A.f": None})
            self.assertIs(compare.call_args.args[1][0], library)
            # The proof stands even when Vox cannot describe the rule.
            check.return_value = dict(public)
            compare.side_effect = issue
            result = editor_session.request(args, root, None)
            self.assertTrue(result["proof"])
            self.assertNotIn("reviews", result)
            self.assertEqual(result["unreviewed"], "unsupported")


if __name__ == "__main__":
    unittest.main()
