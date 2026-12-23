"""Check both layer measurements and require damaged runs to fail."""
import copy
import json
from pathlib import Path
import unittest

import layer_report

DATA = Path(__file__).with_name("data")


class Results(unittest.TestCase):
    def read(self, host):
        return json.loads((DATA / f"layers-{host}.json").read_bytes())

    def test_hosts(self):
        mac, linux = (self.read(host) for host in ("mac", "linux"))
        self.assertEqual((mac["host"]["system"], linux["host"]["system"]), ("Darwin", "Linux"))
        self.assertEqual(mac["sources"], linux["sources"])
        text = layer_report.render(DATA)
        for row in ("| Mac | private edit |", "| Linux VM | changed rule |"):
            self.assertIn(row, text)

    def refuse(self, message, change):
        data = copy.deepcopy(self.read("mac"))
        change(data)
        with self.assertRaisesRegex(ValueError, message):
            layer_report.checked(data)

    def test_damaged_runs(self):
        def swap(data):
            rows = data["measurements"]
            rows[2], rows[3] = rows[3], rows[2]

        self.refuse("misordered", swap)
        self.refuse("misordered", lambda d: d["measurements"].pop())
        self.refuse("seconds", lambda d: d["measurements"][4]["metrics"].update(seconds=0))
        self.refuse("summary", lambda d: d["summary"]["private"]["seconds"].update(ratio=0.5))


if __name__ == "__main__":
    unittest.main()
