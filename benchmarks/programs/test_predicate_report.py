"""Check both review measurements and require damaged trials to fail."""
import copy
import json
from pathlib import Path
import unittest

import predicate_report

DATA = Path(__file__).with_name("data")


class Results(unittest.TestCase):
    def read(self, host):
        return json.loads((DATA / f"predicates-{host}.json").read_bytes())

    def test_hosts(self):
        mac, linux = (self.read(host) for host in ("mac", "linux"))
        self.assertEqual((mac["host"]["system"], linux["host"]["system"]), ("Darwin", "Linux"))
        self.assertEqual(mac["sources"], linux["sources"])
        for name in predicate_report.PROMISES:
            self.assertEqual(mac[name]["digest"], linux[name]["digest"])
        text = predicate_report.render(DATA)
        for row in ("| Mac | Fare.ticket | 2 |", "| Linux VM | Privacy.search | 1 |"):
            self.assertIn(row, text)

    def refuse(self, message, change, name="fares"):
        data = copy.deepcopy(self.read("mac"))
        change(data[name])
        with self.assertRaisesRegex(ValueError, message):
            predicate_report.checked(data, name, {})

    def test_damaged_trials(self):
        def swap(trial):
            rows = trial["measurements"]
            rows[2], rows[3] = rows[3], rows[2]

        self.refuse("misordered", swap)
        self.refuse("misordered", lambda t: t["measurements"].pop())
        self.refuse("seconds", lambda t: t["measurements"][4]["metrics"].update(seconds=0))
        self.refuse("summary", lambda t: t["summary"]["seconds"].update(ratio=0.5))
        self.refuse("different review", lambda t: t.update(occurrences=1))
        self.refuse("different review", lambda t: t.update(promise="Privacy.search ensures other"), "privacy")

    def test_changed_contract(self):
        digests = {"fares": "0" * 64}
        with self.assertRaisesRegex(ValueError, "different review"):
            predicate_report.checked(self.read("linux"), "fares", digests)


if __name__ == "__main__":
    unittest.main()
