"""Check both published comparisons and require damaged trials to fail."""
import json
from pathlib import Path
import unittest
from unittest.mock import patch

import slot_layout
import slot_report


class Results(unittest.TestCase):
    def read(self, host):
        return json.loads((Path(__file__).with_name("data") / f"slots-{host}.json").read_bytes())

    def test_hosts(self):
        a, b = (self.read(host) for host in ("mac", "linux"))
        self.assertEqual(a["changes"], b["changes"])
        self.assertEqual((a["host"]["system"], b["host"]["system"]), ("Darwin", "Linux"))
        for record in (a, b):
            self.assertIn("| dense | 8 |", slot_report.render(record))

    def test_float_control(self):
        trial = self.read("control-mac")
        self.assertEqual(trial["changes"], self.read("mac")["changes"])
        self.assertEqual((trial["rounds"], trial["runs"]), (24, 128))
        costs = slot_report.slot_cost
        probe = {"float": costs.workloads()["float"]}
        with patch.object(costs, "workloads", return_value=probe):
            self.assertIn("| float | direct |", slot_report.render(trial))

    def test_link_order(self):
        main = self.read("mac")
        trial = self.read("layout-mac")
        self.assertIn("| compare |", slot_layout.render(trial, main))
        builds = trial["executables"]["ordered"]["builds"]
        builds["after"]["objects"]["runner.o"] = "different"
        with self.assertRaisesRegex(ValueError, "objects"):
            slot_layout.render(trial, main)

    def test_different_claim(self):
        trial = self.read("mac")
        del trial["builds"]["after"]["clients"]["lines"]["statements"]["Code.contract_paint"]
        with self.assertRaisesRegex(ValueError, "statements"):
            slot_report.audit(trial)

    def test_reordered_runs(self):
        trial = self.read("linux")
        trial["measurements"]["float"]["2"][0]["sequence"] += 1
        with self.assertRaisesRegex(ValueError, "reordered"):
            slot_report.audit(trial)

    def test_changed_summary(self):
        trial = self.read("mac")
        trial["summary"]["skew"]["8"]["seconds"]["ratio"] += 1
        with self.assertRaisesRegex(ValueError, "summary"):
            slot_report.audit(trial)

    def test_different_schedulers(self):
        trial = self.read("mac")
        old, new = (trial["builds"][s]["clients"]["ticks"] for s in ("before", "after"))
        old["runtime"]["aurox__Parallel.o"] = new["runtime"]["aurox__Parallel.o"]
        with self.assertRaisesRegex(ValueError, "native schedulers"):
            slot_report.audit(trial)


if __name__ == "__main__":
    unittest.main()
