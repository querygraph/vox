# One person at a time

[The gate](gate.ml) processes one event at a time. Ignore
an entry when the room is full and an exit when it is empty.
Both the reference and the immutable fold implement this
rule. [The interface](gate.mli) promises the exact transition
at each step. The inductive invariant stays private.

With the development `vox` on your path, run these commands
from the repository root.

```sh
vox check examples/turnstile/gate.ml
vox model examples/turnstile/gate.ml --goal count
make vox-turnstile JOBS=4
```

[The Guide](../../GUIDE.md#can-a-turnstile-count-one-person-twice)
walks through a change that respects the occupancy limit
and still admits two people at once. The `moved` predicate
rules out this bug. [The tests](check.py) replay it in
native code and compare the answers of both correct
versions with a [wider count](tests/native.ml) on 24,553
cases. The caller checks the initial state in [main.ml](main.ml).

[Compare the loop and the fold](../../benchmarks/programs/TURNSTILE.md).
Use 1,024 independent rooms and one million events.
Both versions check the same rule before publication.
