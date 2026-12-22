"""Only a newly audited build with identical kernel inputs may use the last replay."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import capture
import diagnostics
import editor_replay as replay
import editor_session
import project_reader


class SessionEvidence(unittest.TestCase):
    def setUp(self):
        self.inputs = dict(module="a.ml", using="b.ml", only="f", cases=4096,
                           toolchain=dict(compiler="ox", library="lib", binaries=["x", "y"]),
                           driver="driver", policy="policy", rattle="v1",
                           sources={"source/a.ml": "one", "source/b.ml": "two",
                                    "source/b.mli": "signature", "source/a.antt": "law"})
        self.files = {"Lib.antt": b"root", "D/Code.antt": b"code"}
        self.claims = ("c", "d")
        self.log = "receipt\n"
        self.proof = dict(claims=self.claims, kernels=["new", "proved"], axioms=[],
                          log=capture.digest(self.log.encode()), library="lib")
        self.result = dict(key=capture.identity(self.inputs), proof=True, reused=False, evidence=self.proof)
        trial = replay.Attempt(self.inputs, None)
        trial.remember(self.files, self.claims, self.log, "lib")
        self.previous = trial.accept(self.result)
        self.assertNotIn("replaySource", self.result)
        self.edited = dict(self.inputs, sources={**self.inputs["sources"], "source/a.ml": "edited"})

    def test_complete_match(self):
        trial = replay.Attempt(self.edited, self.previous)
        good = trial.lookup(self.files, self.claims)
        self.assertIs(good, self.previous)
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            self.assertEqual(good.stage(folder), (self.log, "lib"))
            self.assertEqual((folder / "log").read_text(), self.log)
            self.assertEqual({k: (folder / k).read_bytes() for k in self.files}, self.files)
        current = dict(self.result, key=capture.identity(self.edited))
        self.assertIs(trial.accept(current), good)
        self.assertEqual(current["replaySource"], self.result["key"])

    def test_every_term_and_request(self):
        for changes in [dict(module="c.ml"), dict(only="g"), dict(using=None), dict(driver="other"),
                        dict(cases=0), dict(policy="other"), dict(rattle="v2"),
                        *(dict(toolchain={**self.inputs["toolchain"], field: "x"})
                          for field in self.inputs["toolchain"]),
                        *(dict(sources={**self.edited["sources"], name: "changed"})
                          for name in ("source/b.mli", "source/a.antt", "source/c.ml"))]:
            trial = replay.Attempt(dict(self.edited, **changes), self.previous)
            self.assertIsNone(trial.lookup(self.files, self.claims), changes)
        for files in ({"Lib.antt": b"root"}, {**self.files, "D/Code.antt": b"code "},
                      {**self.files, "Support.antt": b"extra"}, {**self.files, "Lib.antt": b"changed"}):
            trial = replay.Attempt(self.edited, self.previous)
            self.assertIsNone(trial.lookup(files, self.claims))
        for claims in [("c",), ("d", "c"), ("c", "other")]:
            trial = replay.Attempt(self.edited, self.previous)
            self.assertIsNone(trial.lookup(self.files, claims))
        self.assertIsNone(replay.Attempt(self.inputs, self.previous).lookup(self.files, self.claims))
        with self.assertRaisesRegex(ValueError, "selected function"):
            replay.Attempt(dict(self.edited, only=None), self.previous)

    def test_no_unchecked_candidate(self):
        trial = replay.Attempt(self.inputs, None)
        with self.assertRaises(ValueError):
            trial.accept(self.result)
        trial.remember(self.files, self.claims, self.log, "lib")
        for invalid in [dict(key="other"), dict(proof=False), dict(reused=True)]:
            with self.assertRaises(ValueError):
                trial.accept(dict(self.result, **invalid))
        for invalid in [dict(log="other"), dict(library="changed"), dict(claims=("d",)),
                        dict(kernels=["new"]), dict(axioms=["ax"])]:
            with self.assertRaises(ValueError):
                trial.accept(dict(self.result, evidence=dict(self.proof, **invalid)))

    def test_rejection_does_not_replace_the_last_success(self):
        session = project_reader.Session()
        self.addCleanup(session.close)
        session.replay = self.previous

        def fail(*_args, **_kw):
            session.attempt = replay.Attempt(self.edited, self.previous)
            session.attempt.remember(self.files, self.claims, self.log, "lib")
            raise diagnostics.Issue("a.ml", diagnostics.START, "V305", "contract", "changed")

        args = dict(file="a.ml", provider=None, jobs=2, only="f")
        with tempfile.TemporaryDirectory() as folder, patch("file_check.check", side_effect=fail):
            root = Path(folder).resolve()
            (root / "a.ml").touch()
            with self.assertRaisesRegex(diagnostics.Issue, "changed"):
                editor_session.request(args, root, session)
            self.assertIs(session.replay, self.previous)
            self.assertIsNone(session.attempt)
            for rule in ("limit", "A.f=123", 7):
                with self.assertRaises(ValueError):
                    editor_session.request(dict(args, review=rule), root, session)

            # A changed rule is reported after the proof, which stays reusable.
            def succeed(*_args, **_kw):
                session.attempt = replay.Attempt(self.edited, self.previous)
                session.attempt.lookup(self.files, self.claims)
                return dict(self.result, key=capture.identity(self.edited))

            issue = diagnostics.Issue("a.ml", diagnostics.START, "V306", "contract", "changed")
            with patch("file_check.check", side_effect=succeed), \
                 patch("reviews.compare", side_effect=[["rule"], issue]) as compare:
                result = editor_session.request(dict(args, review="A.f"), root, session)
                self.assertEqual(result["reviews"], ["rule"])
                session.replay = self.previous
                with self.assertRaisesRegex(diagnostics.Issue, "changed"):
                    editor_session.request(dict(args, review="A.f=" + "0" * 64), root, session)
                self.assertEqual(compare.call_args.args[0], {"A.f": "0" * 64})
        self.assertIsNotNone(session.replay)
        self.assertIsNone(session.attempt)
        session.close()
        self.assertIsNone(session.replay)


if __name__ == "__main__":
    unittest.main()
