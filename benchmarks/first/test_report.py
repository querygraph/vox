"""The reporter must keep order, identity, clocks and throughput distinct."""
import copy
import unittest

import measure
import report
from workloads import profiles, schedule


def fixture():
    def sample(index, case):
        readers = case.jobs - 1 if case.phase == "contention" else 0
        wall = (index + 1) * (3 if case.side == "group" else 1)
        return dict(round=index, key=case.key, seconds=wall, cpu=wall * 2, effectiveCpus=2,
                    peakBytes=1 << 20, instructions=None, nanos=[2000] * case.runs,
                    readers=[[7000, 8000, 9800] for _ in range(readers)])

    tools = measure.compile_trial
    return dict(schema=1, host=dict(system="Linux"), rounds=2,
                build=dict(packages={k: dict(version=v) for k, v in tools.VERSIONS.items()},
                           sources=tools.inputs(), evidence="7" * 64),
                allocation={c.key: 111 for c in profiles()},
                times=[sample(i, c) for i, c in schedule(2)])


class Report(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = fixture()
        measure.verify(cls.data)
        cls.cases = {r["key"]: r for r in report.summarize(cls.data)}

    def test_bounds(self):
        self.assertIsNone(report.tails([])["p99Us"])
        self.assertEqual(report.tails(range(1000, 101000, 1000))["p99Us"], 99)

    def test_ratios(self):
        self.assertEqual(len(self.cases), 132)
        row = self.cases["read-sparse-16-group-8-pool"]
        self.assertEqual(row["control"], "read-sparse-16-reuse-1-inline")
        self.assertEqual((row["minMs"], row["medianMs"]), (750, 1125))
        self.assertEqual((row["wallRatio"], row["cpuRatio"]), (3, 3))
        self.assertIsNone(row["instructionRatio"])
        self.assertEqual(row["allocatedBytes"], 111)

    def test_separate_readers(self):
        row = self.cases["contention-sparse-512-ranked-8-inline"]
        self.assertEqual(row["control"], "contention-sparse-512-plain-8-inline")
        self.assertEqual(row["reads"], 42)
        self.assertEqual(row["readsPerSecond"], 15.75)
        self.assertEqual((row["p99Us"], row["readP99Us"]), (2, 9.8))
        self.assertIsNone(row["allocatedBytes"])

    def test_incomplete(self):
        for bad in (lambda r: r["build"]["sources"].popitem(),
                    lambda r: r["allocation"].popitem(),
                    lambda r: r["times"].pop(),
                    lambda r: r["times"].reverse(),
                    lambda r: r["times"][0]["nanos"].pop(),
                    lambda r: r["times"][0].update(nanos=[0] * 12),
                    lambda r: r["times"][-1]["readers"].pop()):
            run = copy.deepcopy(self.data)
            bad(run)
            with self.assertRaises(ValueError):
                measure.verify(run)


if __name__ == "__main__":
    unittest.main()
