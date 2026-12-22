"""A stored kernel run stands only for exactly the same request."""
import json
from pathlib import Path
import tempfile
import unittest

import capture
import replay_store


class Store(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="vox-replays-")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.key = dict(module="a.ml", using={"a.ml": ["b.ml"]}, cases=4096,
                        toolchain=dict(compiler="ox", library="lib", binaries=["x", "y"]),
                        driver="driver", policy="policy", rattle="v1",
                        sources={"source/a.ml": "one", "source/b.ml": "two"})
        self.edited = dict(self.key, sources={**self.key["sources"], "source/b.ml": "private edit"})
        self.files = {"Lib.antt": b"root", "D/Code.antt": b"code"}
        self.claims = ("c", "d")
        self.log = "receipt\n"
        first = replay_store.Attempt(self.root, self.key)
        self.assertIsNone(first.lookup(self.files, self.claims))
        first.remember(self.files, self.claims, self.log, "lib")
        self.assertFalse((self.root / "replays").exists())
        first.commit()

    def test_complete_match(self):
        attempt = replay_store.Attempt(self.root, self.edited)
        good = attempt.lookup(self.files, self.claims)
        self.assertEqual(attempt.prior.origin, capture.identity(self.key))
        folder = self.root / "stage"
        self.assertEqual(good.stage(folder), (self.log, "lib"))
        self.assertEqual((folder / "log").read_text(), self.log)
        self.assertEqual({k: (folder / k).read_bytes() for k in self.files}, self.files)

    def test_every_part_of_the_request(self):
        for field in ("driver", "policy", "rattle", "toolchain"):
            attempt = replay_store.Attempt(self.root, dict(self.edited, **{field: "other"}))
            self.assertIsNone(attempt.lookup(self.files, self.claims), field)
        attempt = replay_store.Attempt(self.root, self.edited)
        for files in ({"Lib.antt": b"root"}, {**self.files, "D/Code.antt": b"code "},
                      {**self.files, "Support.antt": b"extra"}):
            self.assertIsNone(attempt.lookup(files, self.claims))
        for claims in [("c",), ("d", "c"), ("c", "other")]:
            self.assertIsNone(attempt.lookup(self.files, claims))
        # A build that lost its evidence has to prove it again.
        self.assertIsNone(replay_store.Attempt(self.root, self.key).lookup(self.files, self.claims))

    def test_changed_record(self):
        path, = (self.root / "replays").iterdir()
        good = json.loads(path.read_bytes())
        attempt = replay_store.Attempt(self.root, self.edited)
        for change in (dict(output="other"), dict(request={}), dict(extra=1)):
            path.write_text(json.dumps(dict(good, **change)))
            with self.assertRaisesRegex(ValueError, "changed record"):
                attempt.lookup(self.files, self.claims)
        path.unlink()
        path.symlink_to(self.root / "elsewhere")
        with self.assertRaisesRegex(ValueError, "unexpected link"):
            attempt.lookup(self.files, self.claims)

    def test_nothing_without_a_commit(self):
        attempt = replay_store.Attempt(self.root, self.edited)
        attempt.remember({"Lib.antt": b"new"}, self.claims, self.log, "lib")
        other = replay_store.Attempt(self.root, self.key)
        self.assertIsNone(other.lookup({"Lib.antt": b"new"}, self.claims))


if __name__ == "__main__":
    unittest.main()
