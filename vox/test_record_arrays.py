"""Each read returns all fields of one cell at the observed index."""
import unittest

from diagnostics import Issue
import module_project
from test_programs import Capture


HEADER = """type row = { a : int; present : bool; b : int; good : bool; c : int }
"""
READS = HEADER + """let check xs i j =
  if 0 <= i && i < Iarray.length xs && 0 <= j && j < Iarray.length xs then
    let x = Iarray.get xs i in
    let y = Iarray.get xs j in
    i <> j || (x.a = y.a && x.b = y.b && x.c = y.c &&
               x.present = y.present && x.good = y.good)
  else true
[@@vox.check]
"""


class Rows(Capture):
    def proof(self, source):
        project = module_project.Project(self.file)
        native = dict(declarations=self.inspect(source), intBits=31, arrayLimit=1024)
        return project.proof({}, native, 4096)

    def bad(self, source):
        with self.assertRaises(Issue) as error:
            self.proof(source)
        self.assertEqual(error.exception.code, "V110")
        return error.exception.detail

    def test_projection_identity(self):
        code = self.proof(READS).files["Code.antt"].decode()
        self.assertIn("fits₀row", code)
        for i in "₀₁₂₃₄":
            self.assertIn("ap₀ field" + i + "row", code)

    def test_projection_bounds(self):
        source = HEADER + """let first xs =
  if Iarray.length xs = 0 then {a=0; b=0; c=0; present=true; good=true}
  else Iarray.get xs 0
"""
        self.assertIn("Code.safe_first", self.proof(source).targets)

    def test_different_labels(self):
        for left, right in [("a", "b"), ("b", "c"), ("present", "good")]:
            failure = self.bad(READS.replace("y." + left, "y." + right))
            a, i, j = failure["inputs"]
            self.assertEqual((a["length"], i, j), (1, 0, 0))
            row = a["cells"][0]["value"]["fields"]
            self.assertNotEqual(row[left], row[right])

    def test_different_positions(self):
        failure = self.bad(READS.replace("i <> j || ", ""))
        a, i, j = failure["inputs"]
        self.assertNotEqual(i, j)
        self.assertEqual(a["length"], 2)
        self.assertIs(failure["observed"]["value"], False)

    def test_different_arrays(self):
        code = READS.replace("xs i j", "xs ys i j")
        code = code.replace("j < Iarray.length xs", "j < Iarray.length ys")
        failure = self.bad(code.replace("Iarray.get xs j", "Iarray.get ys j"))
        xs, ys, i, j = failure["inputs"]
        self.assertEqual(i, j)
        self.assertNotEqual(xs, ys)

    def test_all_booleans(self):
        code = """type flags = { red : bool; green : bool }
let ok xs =
  Iarray.length xs = 0 || (Iarray.get xs 0).red = (Iarray.get xs 0).red
[@@vox.check]
"""
        self.assertIn("Code.check_ok", self.proof(code).targets)
        self.bad(code.replace(".red =", ".green ="))

    def test_single_integer(self):
        source = """type row = { count : int }
let next xs =
  if Iarray.length xs = 0 then 0 else
    let b = Iarray.get xs 0 in
    if b.count < max_int then b.count + 1 else b.count
"""
        self.assertIn("Code.safe_next", self.proof(source).targets)
        failure = self.bad(source.replace("< max_int", "<= max_int"))
        self.assertEqual(failure["inputs"][0]["cells"][0]["value"]["fields"]["count"], 2**30 - 1)

    def test_delayed_boolean_conflict(self):
        code = HEADER + """let check xs i j =
  if 0 <= i && i < Iarray.length xs && 0 <= j && j < Iarray.length xs then
    let x = Iarray.get xs i in
    let y = Iarray.get xs j in
    if x.good && not y.good then i <> j else true
  else true
[@@vox.check]
"""
        result = self.proof(code).files["Code.antt"].decode()
        self.assertIn("Machine.conflict", result)
        self.assertIn("Machine.transportBit", result)


if __name__ == "__main__":
    unittest.main()
