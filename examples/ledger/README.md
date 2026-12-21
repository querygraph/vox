# Count the credits

Use an ordinary [left fold](ledger.ml) to count nonnegative
entries and a second one to add credits to a nonnegative
opening balance. Keep the two loop invariants private. The
[interface](ledger.mli) states what callers have to supply
and what they get back.

From the repository root, with the development `vox` on
your path, run these commands.

```sh
vox check examples/ledger/ledger.ml
vox model examples/ledger/ledger.ml --goal count
make vox-ledger JOBS=4
```

Vox checks the seed, the update at any live position and
the answer at the end. It writes all eight proofs. The
precondition for `total` belongs to the caller. [The
client](main.ml) tests it before each call.

[The installed tests](check.py) break the initial condition,
an update and a postcondition. An overflowing sum can be
reproduced with two numbers. Removing the upper bound in
the counting invariant also prevents a proof, even though
the implementation is still correct. A separate exercise
fills in a hand proof of a fold that never changes its seed.

The bounds alone do not determine the exact count or balance.
[The native checks](tests/native.ml) compute them independently
using a list filter and wider arithmetic. They visit all
sequences up to length four from eight values including both
integer limits, and one longer array.

[Measure the ledger](../../benchmarks/programs/LEDGER.md).
Compare the two checked folds on 1,024 independent accounts.
A separate caller supplies the scheduling.
