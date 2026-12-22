"""Exercise contract review with the compiler's typed definitions."""
import json
import unittest

import capture
from contract_terms import Contract
from diagnostics import Issue, START
import reviews
from test_programs import Capture


FARE = """let valid age = age >= 0
let standard amount = amount = 250
let adult price = standard price
let correct age price = if age < 12 then price = 0 else adult price
let fare age = if 12 <= age then 250 else 0
  [@@vox.requires valid] [@@vox.ensures correct]
"""


class Terms(Capture):
    def native(self, source):
        return dict(declarations=self.inspect(source), unit="User_input", intBits=63, arrayLimit=1000000)

    def inspect_contract(self, source, name="fare"):
        contract = Contract(self.native(source), self.file.name, "User_input." + name, START)
        result = contract.describe()
        self.assertEqual(result["digest"], capture.identity(result["contract"]))
        return result

    def test_quiet_edits(self):
        expected = self.inspect_contract(FARE)
        self.assertEqual(set(expected["contract"]["definitions"]),
                         {"User_input." + n for n in ("valid", "standard", "adult", "correct")})
        for source in ("(* fares *)\n\n" + FARE,
                       "let earlier x = x\n" + FARE,
                       FARE.replace("amount", "cost"),
                       FARE.replace("if 12 <= age then 250 else 0", "if age < 12 then 0 else 250")):
            with self.subTest(source=source):
                self.assertEqual(expected, self.inspect_contract(source))

    def test_change_the_actual_rules(self):
        expected = self.inspect_contract(FARE)
        for source in (FARE.replace("age >= 0", "age > 0"), FARE.replace("price = 0", "0 = price"),
                       FARE.replace("age < 12", "age <= 11"),
                       FARE.replace("amount = 250", "amount <= 250"),
                       FARE.replace("amount = 250", "(amount : int) = amount")):
            with self.subTest(source=source):
                self.assertNotEqual(expected["digest"], self.inspect_contract(source)["digest"])

    def test_bad_call_identity(self):
        native = self.native(FARE)
        standard, adult = native["declarations"][1:3]
        self.assertEqual(adult["body"]["uid"], standard["uid"])
        adult["body"]["uid"] = "Other.1"
        with self.assertRaisesRegex(Issue, "Missing checked definition"):
            Contract(native, self.file.name, "User_input.fare", START).describe()

    def test_check_is_the_rule(self):
        first = "let free x = x = (x : int) [@@vox.check]"
        self.assertNotEqual(self.inspect_contract(first, "free"),
                            self.inspect_contract(first.replace("= (x", "<= (x"), "free"))

    def test_constructor_order(self):
        text = """type token = Adult | Child
let ok (_ : token) (_ : token) = true
let grant (k : token) = k [@@vox.ensures ok]
"""
        expected = self.inspect_contract(text, "grant")
        self.assertIn("User_input.token", expected["contract"]["types"])
        self.assertNotEqual(expected, self.inspect_contract(text.replace("Adult | Child", "Child | Adult"), "grant"))

    def test_bindings_in_a_recursive_rule(self):
        source = """let rec everything (xs : bool list) = match xs with
  | [] -> true
  | _ :: ys -> everything ys
[@@vox.check]"""
        result = self.inspect_contract(source, "everything")
        self.assertEqual(list(result["contract"]["definitions"]), ["User_input.everything"])
        self.assertEqual(result, self.inspect_contract("let earlier x = x\n" + source, "everything"))

    def test_long_helper_chain(self):
        helpers = ["let f0 (x : int) = x"] + [f"let f{i} x = f{i-1} x" for i in range(1, 401)]
        helpers.append("let ok x = f400 x = x [@@vox.check]")
        result = self.inspect_contract("\n".join(helpers), "ok")
        self.assertEqual(len(result["contract"]["definitions"]), 402)

    def test_wrap_has_meaning_but_no_position(self):
        source = "let ok n = ((n + 0)[@vox.wrap]) = n [@@vox.check]"
        pinned = self.inspect_contract(source, "ok")
        self.assertEqual(pinned, self.inspect_contract("\n\n" + source, "ok"))
        self.assertNotEqual(pinned, self.inspect_contract(source.replace("[@vox.wrap]", ""), "ok"))

    def test_record_projection_and_binders(self):
        source = """type color = { data : int; alpha : int }
let opaque c = c.alpha = c.alpha [@@vox.check]"""
        pinned = self.inspect_contract(source, "opaque")
        self.assertEqual(pinned, self.inspect_contract("let earlier x = x\n" + source, "opaque"))
        self.assertNotEqual(pinned, self.inspect_contract(source.replace("c.alpha", "c.data"), "opaque"))

    def test_move_assertions_and_private_loops(self):
        examples = [
            ("ok", "let ok b = assert (b = (b : int)); b = b [@@vox.check]", "assert (b =", "assert (b <="),
            ("copy", """let direct (xs : int iarray) =
  let out = Array.make (Iarray.length xs) 0 in
  for i = 0 to Iarray.length xs - 1 do out.(i) <- Iarray.get xs i done;
  Iarray.of_array out
let copy (xs : int iarray) = Iarray.map (fun x -> x) xs
[@@vox.same_as direct]""", "out.(i) <- Iarray.get xs i", "out.(i) <- 0"),
            ("ok", """let count (xs : bool iarray) =
  let n = ref 0 in
  for i = 0 to Iarray.length xs - 1 do if Iarray.get xs i then incr n done;
  !n
let ok xs = count xs >= 0 [@@vox.check]""", "incr n", "decr n"),
        ]
        for name, source, old, new in examples:
            with self.subTest(edit=old):
                expected = self.inspect_contract(source, name)
                moved = "(* another definition *)\nlet unrelated x = x\n" + source
                self.assertEqual(expected, self.inspect_contract(moved, name))
                self.assertNotEqual(expected, self.inspect_contract(source.replace(old, new), name))

    def test_argument_order_is_significant(self):
        source = """let before (a : int) b = a <= b
let ok x y = before x y
let price (x : int) = x [@@vox.ensures ok]"""
        self.assertNotEqual(self.inspect_contract(source, "price"),
                            self.inspect_contract(source.replace("before x y", "before y x"), "price"))

    def test_no_definition_for_an_arbitrary_callback(self):
        source = "let yes (f : bool -> bool) b = if f b then true else true [@@vox.check]"
        with self.assertRaisesRegex(Issue, "callback"):
            self.inspect_contract(source, "yes")

    def test_contexts_must_agree(self):
        source = self.native(FARE)
        other = self.native(FARE.replace("amount = 250", "amount <= 250"))
        row = dict(name="fare", span=START, public=True, claims=[dict(kind="contract")],
                   promise="requires valid ensures correct")
        unit = dict(unit="User_input", file=self.file.name, role="client", functions=[row])

        def report(record, name):
            folder = self.work / name
            folder.mkdir()
            (folder / "native.json").write_text(json.dumps(record))
            return dict(files=[unit], evidence=dict(directory=str(folder), capture=capture.identity(record)))

        rows = [report(source, "one"), report(other, "two")]
        with self.assertRaisesRegex(Issue, "inconsistent contracts"):
            reviews.compare({"User_input.fare": None}, rows, self.file.name)

    def test_submitted_digest(self):
        value = self.inspect_contract(FARE)["digest"]
        arg = "User_input.fare"
        self.assertEqual(reviews.parse([arg]), {arg: None})
        self.assertEqual(reviews.parse([arg + "=" + value]), {arg: value})
        for invalid in (arg + "=", arg + "=ab", arg + "=" + "z" * 64, "fare", "a.fare", "Path.A.fare"):
            with self.assertRaises(ValueError):
                reviews.parse([invalid])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            reviews.parse([arg, arg + "=" + value])

    def test_review_only_an_audited_contract(self):
        native = self.native(FARE)
        key = "User_input.fare"
        row = dict(name="fare", span=START, public=True, claims=[dict(kind="contract")],
                   promise="requires valid ensures correct")
        unit = dict(unit="User_input", file=self.file.name, role="client", functions=[row])
        evidence = dict(directory=str(self.work), capture=capture.identity(native))
        report = dict(files=[unit], evidence=evidence)
        file = self.work / "native.json"
        file.write_text(json.dumps(native))
        first, = reviews.compare({key: None}, [report, report], self.file.name)
        self.assertEqual(first["occurrences"], 2)
        self.assertFalse(first["matched"])
        matched, = reviews.compare({key: first["digest"]}, [report], self.file.name)
        self.assertTrue(matched["matched"])
        with self.assertRaisesRegex(Issue, "changed contract"):
            reviews.compare({key: "0" * 64}, [report], self.file.name)
        for changes in (dict(public=False), dict(outside=True), dict(claims=[dict(kind="law")])):
            bad = dict(report, files=[dict(unit, functions=[dict(row, **changes)])])
            with self.assertRaisesRegex(Issue, "cannot review"):
                reviews.compare({key: first["digest"]}, [report, bad], self.file.name)
        file.write_text("{}")
        with self.assertRaisesRegex(ValueError, "changed native"):
            reviews.compare({key: None}, [report], self.file.name)


if __name__ == "__main__":
    unittest.main()
