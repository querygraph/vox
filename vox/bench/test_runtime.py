"""Regression checks for the runtime comparison contract."""
import unittest

from bench.runtime import domains
from bench.trials import arguments, parse_metrics, summarize


class Runtime(unittest.TestCase):
    def test_budget_never_oversubscribes(self):
        self.assertEqual(domains(36, 8, 36), [1, 8, 36])
        self.assertEqual(domains(8, 8, 36), [1, 8])
        self.assertEqual(domains(36, 8, 4), [1, 4])
        self.assertEqual(domains(1, 8, 1), [1])
        with self.assertRaises(ValueError):
            domains(0, 1, 1)

    def test_same_histogram_bytes(self):
        files = dict(hot="many", balanced="all")
        for workload, path in files.items():
            external = arguments("cpp", 8, 1, workload, files, True)
            native = arguments("observed", 8, 1, workload, files, True)
            self.assertEqual(native, ["application", *external])
            self.assertEqual(external, ["8", "1", path])

    def test_process_units(self):
        linux = parse_metrics("peak 2048\n", "Linux", True)
        self.assertEqual(linux, dict(peakBytes=2048*1024, instructions=None))
        mac = parse_metrics("work 1.0 2.5\n 4096 maximum resident set size\n"
                            " 200 instructions retired\n", "Darwin", False)
        self.assertEqual((mac["effectiveCpus"], mac["instructions"], mac["peakBytes"]),
                         (2.5, 200, 4096))
        for log in ("peak 20\n", "work 0 1.0\npeak 20", "work 1 1\npeak 0"):
            with self.assertRaises(ValueError):
                parse_metrics(log, "Linux", False)

    def test_ordered_workload(self):
        self.assertEqual(arguments("observed", 8, 16, "ordered", {}, False),
                         ["ordered", "8", "16", "-"])

    def test_pairing(self):
        sides = ["a", "b"]
        data = [dict(side=s, round=r, metrics=dict(seconds=10 if s=="a" else 5))
                for r in range(3) for s in sides]
        data[0]["metrics"]["seconds"] = 0.1
        self.assertEqual(summarize(data, sides, 2)["seconds"]["ratio"], 0.5)
        with self.assertRaises(ValueError):
            summarize(data[:-1], sides, 2)
        data[-1]["metrics"]["seconds"] = None
        with self.assertRaises(ValueError):
            summarize(data, sides, 2)
