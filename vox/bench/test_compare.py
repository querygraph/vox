"""Keep performance reports as strict about missing work as bad timings."""
import unittest

from bench.stats import paired
from compare import declarations, parse, timing
from policy import LEAN_COMMIT


class Comparison(unittest.TestCase):
    def test_paired_ratios(self):
        result = paired([3, 4, 70], [6, 8, 7])
        self.assertEqual(result["b"], {"min": 6, "median": 7})
        self.assertEqual(result["ratio"], 2)
        for a, b in [([], []), ([1, 2], [2])]:
            with self.assertRaises(ValueError):
                paired(a, b)

    def test_time(self):
        def read(line):
            return timing("frontend " + line, "frontend")
        self.assertEqual(read("1 0.5 0.25 42")["cpu"], 0.75)
        for line in ("nan 1 1 4", "1 -1 2 4", "1 1 -1 4", "1 1 inf 4", "1 0 0 0"):
            with self.assertRaises(ValueError):
                read(line)

    def test_declarations(self):
        prefix = "src/Lib.antt: 19 declaration(s) admitted"
        ok = prefix + ", 0 rejected, 0 with holes"
        self.assertEqual(declarations(ok), (19, 19))
        self.assertEqual(declarations(ok + "; 17 from the cache ON TRUST, reused"), (19, 2))
        self.assertEqual(declarations(prefix + " (unchanged since it was last checked, cached)"),
                         (19, 0))
        for invalid in [ok.replace("0 rejected", "10 rejected"), ok + "\n" + ok,
                        ok + "; 20 from the cache ON TRUST, reused", prefix, "", ok + " ???"]:
            with self.assertRaises(ValueError):
                declarations(invalid)

    def test_missing_trial(self):
        header = ("0" * 64 + "  prover\n") * 4 + LEAN_COMMIT + "\nLinux\n"
        with self.assertRaisesRegex(ValueError, "missing 1 0 antt original"):
            parse(header + "@@finished\n", [1], 1, {})
        with self.assertRaisesRegex(ValueError, "expected 1 0 antt original"):
            parse(header + "@@sample 1 0 lean original\n@@finished\n", [1], 1, {})
