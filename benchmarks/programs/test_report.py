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
