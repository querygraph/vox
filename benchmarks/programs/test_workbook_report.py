"""Regenerate per-round comparisons and reject incomplete workbook data."""
from contextlib import redirect_stdout
import io
import unittest

from workbook_report import MODES, table, validate


def observations(compare):
    drivers = {"current": "b" * 64, "reference": "a" * 64} if compare else {"current": "a" * 64}
    sides = list(drivers)
    rows = []
    for i in range(1, 3):
        for name in (sides if i == 1 else sides[::-1]):
            secs = (5, 6)[i - 1] if drivers[name][0] == "b" else (10, 30)[i - 1]
            for mode in MODES:
                rows.append(dict(round=i, side=name, mode=mode, seconds=secs,
                                 cpu=secs, peakBytes=2**20, instructions=None))
    return dict(rounds=2, jobs=8, sources="c" * 64, evidence="d" * 64, drivers=drivers,
                measurements=rows, host=dict(system="Linux"))


class Workbook(unittest.TestCase):
    def setUp(self):
        self.initial = observations(False)
        self.runs = observations(True)

    def test_paired_ratios(self):
        out = io.StringIO()
        with redirect_stdout(out):
            table(self.initial)
            table(self.runs, self.initial)
        self.assertIn("cold | current | 10.000 / 20.000", out.getvalue())
        # Median of 5/10 and 6/30 is 0.35. Ratio of medians would be 0.275.
        self.assertIn("edit | ratio | 0.350 | 0.350 | 1.000 | — |", out.getvalue())

    def test_successive_changes(self):
        next_run = observations(True)
        next_run["drivers"] = dict(current="e" * 64, reference=self.runs["drivers"]["current"])
        self.assertEqual(validate(next_run, self.runs, self.initial), ["current", "reference"])
        with self.assertRaisesRegex(ValueError, "disagree"):
            validate(next_run, self.initial)
        self.initial["evidence"] = "a" * 64
        with self.assertRaisesRegex(ValueError, "disagree"):
            validate(next_run, self.runs, self.initial)

    def test_order(self):
        rows = self.runs["measurements"]
        rows[0], rows[1] = rows[1], rows[0]
        with self.assertRaisesRegex(ValueError, "order"):
            validate(self.runs, self.initial)

    def test_identity(self):
        for field in ("sources", "evidence", "drivers", "host", "jobs"):
            bad = self.initial | {field: {"drivers": {"current": "f" * 64},
                                          "host": {"system": "Darwin"},
                                          "jobs": 1}.get(field, "e" * 64)}
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "disagree"):
                validate(self.runs, bad)

    def test_offline_pairs(self):
        repeat = dict(self.runs)
        repeat["measurements"] = [dict(r) for r in self.runs["measurements"] if r["mode"] == "offline"]
        for row in repeat["measurements"]:
            del row["mode"]
        out = io.StringIO()
        with redirect_stdout(out):
            table(self.runs, self.initial, repeat=repeat)
        self.assertIn("offline, fixed | ratio | 0.350 | 0.350 | 1.000 | — |", out.getvalue())
        with self.assertRaisesRegex(ValueError, "different inputs"):
            table(self.runs, self.initial, repeat=repeat | {"jobs": 1})
        repeat["measurements"].pop()
        with self.assertRaisesRegex(ValueError, "order"):
            table(self.runs, self.initial, repeat=repeat)

    def test_incomplete_counter(self):
        self.runs["measurements"][0]["instructions"] = 1000
        with self.assertRaisesRegex(ValueError, "instructions"):
            validate(self.runs, self.initial)


if __name__ == "__main__":
    unittest.main()
