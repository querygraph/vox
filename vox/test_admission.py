"""The accepting branch publishes exactly the cells from a checked batch."""
import unittest

import derive
from diagnostics import Issue
from test_parallel import ParallelCase


PUBLIC = """let valid (xs : int iarray) =
  Iarray.for_all (fun n -> n < max_int) xs

let later (xs : int iarray) i n =
  0 <= i && i < Iarray.length xs && Iarray.get xs i < n

let step (xs : int iarray) =
  Aurox.Parallel.init ~jobs:4 ~grain:8 (Iarray.length xs)
    (fun i -> Iarray.get xs i + 1)
[@@vox.requires valid]
[@@vox.ensures_each later]

let run (xs : int iarray) =
  if valid xs then Some (step xs) else None
"""


class Publication(ParallelCase):
    def generate(self, src):
        return self.program(src).prove(None, derive.Budget(4096))["Code.antt"].decode()

    def test_entry_preserves_predicate_and_schedule(self):
        model = self.program(PUBLIC).model()
        self.assertIn("Parallel.Admitted (run", model["goals"]["run"]["goal"])
        self.assertIn("later lo₀ hi₀", model["goals"]["run"]["goal"])
        route = model["entryPoints"]["run"]
        self.assertEqual(route["worker"]["name"], "step")
        info = model["parallel"]["calls"]["step"]
        self.assertEqual((info["jobs"], info["grain"]), (4, 8))
        self.assertIn("Entry.Both", model["support"]["Code/Parallel.antt"])
        code = self.generate(PUBLIC)
        self.assertEqual(code.count("Guard.prove "), 1)
        self.assertIn("Parallel.admit (run", code)
        self.assertIn("(contract_step lo₀ hi₀", code)

    def test_permission_to_return_any_value_does_not_allow_failure(self):
        no_post = PUBLIC.replace("[@@vox.ensures_each later]", "")
        code = self.generate(no_post)
        self.assertIn("Direct.each (Machine.Fits", code)
        with self.assertRaisesRegex(Issue, "every index"):
            self.program(no_post.replace("Iarray.get xs i + 1", 'if i = 0 then invalid_arg "empty" else i'))

    def test_require_proof_of_unreachable_exception(self):
        src = PUBLIC.replace("Iarray.get xs i + 1",
                             'if Iarray.get xs i = max_int then invalid_arg "max" else Iarray.get xs i + 1')
        self.assertIn("Parallel.admit (run", self.generate(src))
        with self.assertRaises(Issue) as failure:
            self.generate(src.replace("= max_int", "= 0"))
        self.assertEqual(failure.exception.code, "V110")

    def test_wrapping_is_not_a_valid_increment(self):
        with self.assertRaises(Issue) as failure:
            self.generate(PUBLIC.replace("n < max_int", "n <= max_int"))
        self.assertEqual(failure.exception.code, "V110")
        self.assertEqual(failure.exception.detail["fault"]["kind"], "overflow")

    def test_reject_unvalidated_worker(self):
        with self.assertRaises(Issue):
            self.program(PUBLIC.replace("[@@vox.requires valid]", ""))


if __name__ == "__main__":
    unittest.main()
