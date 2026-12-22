"""An expectation checks a public result in each audited context."""
import unittest

from diagnostics import Issue, START
import expectations


RULE = "requires valid ensures standard"
QUERY = "Rate.quote " + RULE


def report(**changes):
    row = dict(name="quote", public=True, span=[[7, 0], [7, 20]], promise=RULE,
               claims=[dict(kind="contract")])
    row.update(changes)
    return dict(files=[dict(unit="Rate", file="rate.ml", functions=[row])], evidence={})


class Expectations(unittest.TestCase):
    def test_names_and_clauses(self):
        parsed = expectations.parse(["  Rate.quote  " + RULE, "Cart.handles check"])
        self.assertEqual(parsed, {"Rate.quote": RULE, "Cart.handles": "check"})
        for rule in ("", "quote check", "rate.quote check", "Cart.m.f check", "Cart. check",
                     "Cart.f", "Cart.f law", "Cart.f requires ok", "Cart.f invariant good",
                     "Cart.f ensures", "Cart.f ensures M.good", "Cart.f check check",
                     "Cart.f requires 1 check", "Cart.f ensures p requires ok"):
            with self.subTest(rule=rule), self.assertRaises(ValueError):
                expectations.parse([rule])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            expectations.parse([QUERY, "Rate.quote check"])

    def test_effective_rules(self):
        pred = dict(name="p")
        self.assertIsNone(expectations.promise(dict(requires=pred, invariant=pred)))
        self.assertIsNone(expectations.promise(dict(step=pred)))
        self.assertEqual(expectations.promise(dict(check=START)), "check")
        self.assertEqual(expectations.promise(dict(requires=pred, check=START)), "requires p check")
        for rule in ("ensures", "ensures_each", "same_as", "first", "test"):
            self.assertEqual(expectations.promise({rule: pred}), rule + " p")
            self.assertEqual(expectations.promise({rule: pred, "requires": pred}),
                             "requires p " + rule + " p")
            self.assertEqual(expectations.parse(["A.f " + rule + " p"]), {"A.f": rule + " p"})

    def test_checked_each_time(self):
        reports = [report(), report(claims=[dict(kind="proof"), dict(kind="law")])]
        found = expectations.compare(expectations.parse([QUERY]), reports, "vox.project.json")
        self.assertEqual(found, [dict(function="Rate.quote", promise=RULE, occurrences=2,
                                       callers=dict(direct=[], indirect=[]))])

    def test_callers_at_any_depth(self):
        def module(unit, **assumes):
            return dict(files=[dict(unit=unit)], evidence=dict(assumes=assumes))

        reports = [module("Rate"), module("Cart", total=["Rate.quote"], size=["Rate.other"]),
                   module("Order", pay=["Cart.total"], print=["Cart.size"]),
                   module("Shop", buy=["Order.pay", "Rate.quote"], open=["Order.pay"])]
        self.assertEqual(expectations.callers("Rate.quote", reports),
                         dict(direct=["Cart.total", "Shop.buy"], indirect=["Order.pay", "Shop.open"]))
        self.assertEqual(expectations.callers("Shop.buy", reports), dict(direct=[], indirect=[]))

    def test_missing_or_changed(self):
        requests = expectations.parse([QUERY])
        for actual, changes in [
                ("private function", dict(public=False)),
                ("outside the proof", dict(outside=True)),
                ("no such function", dict(name="estimate")),
                ("no direct result proof", dict(claims=[])),
                ("no direct result proof", dict(claims=[dict(kind="safe"), dict(kind="law")])),
                ("no public result rule", dict(promise=None)),
                ("requires later ensures standard", dict(promise="requires later ensures standard")),
                ("ensures standard", dict(promise="ensures standard")),
                ("requires valid ensures free", dict(promise="requires valid ensures free"))]:
            with self.subTest(actual=actual), self.assertRaises(Issue) as caught:
                expectations.compare(requests, [report(), report(**changes)], "vox.project.json")
            fault = caught.exception
            self.assertEqual((fault.code, fault.path), ("V305", "rate.ml"))
            self.assertEqual(fault.detail, dict(function="Rate.quote", expected=RULE, actual=actual))
            self.assertEqual(fault.span, START if "name" in changes else [[7, 0], [7, 20]])
        with self.assertRaises(Issue) as caught:
            expectations.compare(requests, [], "vox.project.json")
        self.assertEqual((caught.exception.path, caught.exception.detail["actual"]),
                         ("vox.project.json", "missing unit"))


if __name__ == "__main__":
    unittest.main()
