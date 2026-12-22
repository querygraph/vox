"""Independently check published paired measurements and damaged copies."""
from pathlib import Path
import unittest

import report


class PublishedTables(unittest.TestCase):
    root = Path(__file__).with_name("data")

    def test_native_build_and_timing(self):
        build, native = report.tables(self.root, ["adjust"], ["adjust", "monotone"], ["mac", "linux"])
        self.assertEqual(len(build), 10)
        self.assertEqual(len(native), 20)
        self.assertEqual(native[0][2], "direct")
        self.assertEqual(native[0][4], "1.00×")
        self.assertEqual(native[-1][-1], "—")

    def test_zero_is_a_real_measurement(self):
        from trees import allocated
        self.assertEqual(allocated(b"allocated 0\n"), 0)
        self.assertEqual(allocated(b"allocated 24\n"), 24)
        for invalid in (b"", b"allocated 00\n", b"allocated -1\n", b"allocated 0\nerror\n"):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                allocated(invalid)
        trial = report.read(self.root, "linux", "adjust")
        trial["allocation"]["0"] = 0
        self.assertEqual(next(report.executions(trial))[-2], "0.000")
        for invalid in (-1, False, 0.0, None):
            trial["allocation"]["0"] = invalid
            with self.subTest(invalid=invalid), self.assertRaisesRegex(ValueError, "allocation"):
                next(report.executions(trial))
        del trial["allocation"]["0"]
        with self.assertRaisesRegex(ValueError, "allocation"):
            next(report.executions(trial))

    def test_registered_pairs_remain_distinct(self):
        from trees import compatible
        from projects import BUILDS
        for first, second, folder in (("develop", "expose", "exposure"),
                                      ("oneframe", "roll", "photos")):
            self.assertTrue(compatible(first, second))
            self.assertEqual(BUILDS[first].folder, Path("examples", folder))

    def test_schedule(self):
        from trees import JOBS, compatible, schedule
        self.assertFalse(compatible("inverting", "straight"))
        self.assertFalse(compatible("channel", "pack"))
        self.assertFalse(compatible("adjust", "adjust"))
        self.assertTrue(compatible("adjust", "monotone"))
        names = ["adjust", "monotone"]
        groups = {n: [] for n in names}
        steps = list(schedule(names, 12))
        self.assertEqual(steps[:4], [(1, 0, names[0]), (1, 0, names[1]), (1, 1, names[0]), (1, 1, names[1])])
        self.assertEqual(steps[2 * len(JOBS)], (2, 8, names[1]))
        for seq, (index, jobs, name) in enumerate(steps):
            groups[name].append(dict(side=jobs, round=index, sequence=seq))
        pairs = {}
        for name in names:
            trial = dict(pair=dict(id="session", workloads=names), runs=16, rounds=12,
                         build=dict(executable="same"), host={}, measurements=groups[name])
            report.check_pair(trial, name, pairs)
        trial["pair"] = dict(id="other", workloads=names)
        with self.assertRaisesRegex(ValueError, "mixed"):
            report.check_pair(trial, name, pairs)
        trial["measurements"][2]["sequence"] += 1
        with self.assertRaisesRegex(ValueError, "position"):
            report.check_pair(trial, name, pairs)

    def test_order(self):
        data = report.read(self.root, "mac", "build-adjust")
        rows = data["measurements"]
        rows[0], rows[1] = rows[1], rows[0]
        with self.assertRaisesRegex(ValueError, "order"):
            list(report.builds(data))

    def test_summary(self):
        data = report.read(self.root, "linux", "adjust")
        data["summary"]["2"]["seconds"]["ratio"] += 1
        with self.assertRaisesRegex(ValueError, "summary"):
            list(report.executions(data))

    def test_missing(self):
        data = report.read(self.root, "mac", "adjust")
        del data["measurements"][-1]
        with self.assertRaisesRegex(ValueError, "incomplete"):
            list(report.executions(data))

    def test_mixed_revisions(self):
        with self.assertRaisesRegex(ValueError, "same Vox sources"):
            report.tables(self.root, ["cursor", "adjust"], [], ["mac", "linux"])


if __name__ == "__main__":
    unittest.main()
