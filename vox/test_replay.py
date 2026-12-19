"""Adversarial tests use copies. Never edit a previously checked build."""
from copy import deepcopy
import json
import unittest
from unittest.mock import patch

import replay
import model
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

    def test_publication(self):
        init = replay.render(self.program, "init")
        for old, new in [(b"retires p d held = suc d < p", b"retires p d held = d < p"),
                         (b"Joined n g p k phases", b"Joined n g zero k phases")]:
            with self.assertRaisesRegex(ValueError, "contract mismatch"):
                replay.checked_source("init", self.program, init.replace(old, new))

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

    def test_interrupt(self):
        with patch.object(replay, "lean", side_effect=TimeoutError), \
             patch.object(replay, "publish") as published:
            with self.assertRaises(TimeoutError):
                replay.replay("lean", 1)
            published.assert_not_called()


if __name__ == "__main__":
    unittest.main()
