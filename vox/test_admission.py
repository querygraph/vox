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


POOLED = (PUBLIC.replace("let step ", "let step pool ")
          .replace("~jobs:4", "~pool ~jobs:4")
          .replace("let run ", "let run workers ")
          .replace("Some (step xs)", "Some (step workers xs)"))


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

    def test_keep_pool_identity_out_of_the_guard(self):
        program = self.program(POOLED)
        model = program.model()
        call = model["parallel"]["calls"]["step"]
        route = model["entryPoints"]["run"]
        self.assertEqual(call["pool"]["name"], "pool")
        self.assertEqual(route["pool"]["name"], "workers")
        self.assertEqual(route["pool"]["parameter"], 0)
        self.assertEqual(route["arguments"], [1])
        self.assertEqual(call["lengthParameter"], 1)
        self.assertIn("Code.Parallel.pooled_init", model["parallel"]["scheduler"])
        self.assertIn("order positive (reused", model["support"]["Code/Parallel.antt"])
        self.assertIn("Parallel.admit (run", self.generate(POOLED))
        self.assertNotIn("workers", model["goals"]["run"]["goal"])

    def test_no_capability_alias_or_substitution(self):
        wrong_parameter = POOLED.replace("run workers", "run (first : Aurox.Parallel.pool) workers")
        extra = POOLED.replace("run workers", "run workers (extra : Aurox.Parallel.pool)")
        late = POOLED.replace("run workers (xs : int iarray)", "run (xs : int iarray) workers")
        rebound = POOLED.replace("step workers xs", "step (let next = workers in next) xs")
        indirect = POOLED.replace("if valid xs", "let next = workers in if valid xs")
        for src in (wrong_parameter, extra, late, rebound, indirect):
            with self.subTest(src=src), self.assertRaises(Issue):
                self.program(src)

    def test_cannot_use_a_pool_parameter_as_checked_data(self):
        guard = POOLED.replace("valid (xs", "valid (p : Aurox.Parallel.pool) (xs").replace(
            "if valid xs", "if valid workers xs")
        with self.assertRaises(Issue):
            self.program(guard)
        dropped = PUBLIC.replace("run (xs", "run (p : Aurox.Parallel.pool) (xs")
        with self.assertRaises(Issue):
            self.program(dropped)

    def test_different_validated_data_are_still_rejected(self):
        src = POOLED.replace("step workers xs", "step workers (Iarray.map succ xs)")
        with self.assertRaises(Issue):
            self.program(src)

    def test_reject_unvalidated_worker(self):
        with self.assertRaises(Issue):
            self.program(PUBLIC.replace("[@@vox.requires valid]", ""))


if __name__ == "__main__":
    unittest.main()
