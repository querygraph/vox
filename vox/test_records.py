"""Order, ownership of labels and finite field cases for immutable records."""
from copy import deepcopy
import unittest

import data_example
from diagnostics import Issue
import lower
import module_api
from test_programs import Capture

DECL = "type 'a item = { owner : 'a; first : bool; second : bool }\n"
SOURCE = DECL + """let make owner first second = { second; owner; first }
let swap b = { b with first = b.second; second = b.first }
let left {first; _} = first
let verify record = (swap record).first = record.second [@@vox.check]
"""


class Records(Capture):
    def test_layout(self):
        rows = self.inspect(SOURCE)
        d, make, swap, left, verify = rows
        self.assertEqual([item["name"] for item in d["labels"]], ["owner", "first", "second"])
        self.assertEqual([p["slot"] for p in make["body"]["args"]], [0, 1, 2])
        self.assertIsNone(swap["body"]["args"][0])
        self.assertEqual(swap["body"]["args"][1]["index"], 2)
        self.assertEqual(swap["body"]["args"][1]["uid"], d["labels"][2]["uid"])
        self.assertEqual([p["op"] for p in left["params"][0]["args"]], ["any", "bind", "any"])
        code = lower.render(self.file.name, rows, 4).decode()
        self.assertIn("Make_item : A₀ → Bool → Bool → (item A₀)", code)
        self.assertIn("make {A₀ = A₀} x₀ x₁ x₂ = (Make_item x₀ x₁ x₂)", code)
        self.assertIn("check_verify (Make_item v₀x₀ true false)", code)
        self.assertEqual(code.count(" = refl"), 4)
        self.assertIn("item A₀", lower.goal(verify)["goal"])

    def test_agreement(self):
        sig = self.inspect(DECL + "val left : 'a item -> bool\nval verify : 'a item -> bool", interface=True)
        body = self.inspect(SOURCE)
        report = dict(signature=dict(declarations=sig), declarations=body)
        public = module_api.declarations(self.file.name, report)
        self.assertEqual(public[0]["name"], "item")
        d = sig[0]
        d["labels"][1], d["labels"][2] = d["labels"][2], d["labels"][1]
        with self.assertRaisesRegex(Issue, "without specialization"):
            module_api.declarations(self.file.name, report)

    def test_projection_evidence(self):
        original = self.inspect(SOURCE)
        for field, other in (("index", 1), ("label", "first"), ("uid", "other.1"), ("width", 4)):
            rows = deepcopy(original)
            rows[2]["body"]["args"][1][field] = other
            with self.subTest(field=field), self.assertRaises(Issue):
                lower.render(self.file.name, rows, 4)

    def test_same_field_name(self):
        rows = self.inspect("""type left = { code : bool; tag : bool }
type right = { tag : bool; code : bool }
let first (x : left) = x.code
let second (x : right) = x.code
let ok (x : left) = first x = x.code [@@vox.check]
""")
        self.assertEqual([rows[i]["body"]["index"] for i in (2, 3)], [0, 1])
        self.assertNotEqual(rows[2]["body"]["uid"], rows[3]["body"]["uid"])
        self.assertIn(b"Make_right", lower.render(self.file.name, rows))
        calls = list(data_example.calls("Case", rows))
        self.assertEqual(len(calls), 4)
        self.assertTrue(all("Case.left" in args[0] for _, args in calls))

    def test_budget_before_product(self):
        decl = "type bits = {" + "; ".join(f"b{i} : bool" for i in range(70)) + "}\n"
        rows = self.inspect(decl + "let covers (b : bits) = b.b1 || not b.b1 [@@vox.check]")
        with self.assertRaisesRegex(Issue, str(2**70)) as limit:
            lower.render(self.file.name, rows)
        self.assertEqual("V402", limit.exception.code)
        self.assertIn(b"Goal_covers", lower.render(self.file.name, rows, 0, manual={"covers"}))

    def test_concrete_instantiation(self):
        rows = self.inspect(DECL + "let ok (i : bool item) = i.owner || not i.owner [@@vox.check]")
        self.assertEqual(lower.render(self.file.name, rows, 8).count(b" = refl"), 8)
        calls = list(data_example.calls("Example", rows))
        self.assertEqual(len(calls), 8)
        self.assertIn("Example.second = true", calls[-1][1][0])

    def test_unsupported(self):
        for src in [
            "type t = { mutable live : bool }\nlet read t = t.live",
            "type t = { same : 'a. 'a -> 'a }",
            "type t = { check : bool -> bool }",
            "type flag = { ok : bool }\ntype other = Make_flag",
            "type r = { ok : bool }\nlet same a b = (a : r) = b",
        ]:
            with self.subTest(src=src), self.assertRaises(Issue) as failure:
                self.model(src)
            self.assertEqual(failure.exception.code, "V201")


if __name__ == "__main__":
    unittest.main()
