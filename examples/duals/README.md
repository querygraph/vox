# One peer for each plan

[Build a communication plan](../../GUIDE.md#can-one-proof-cover-a-whole-batch).
With [AnTT configured](../../GUIDE.md#configure-antt-once), run

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/duals
vox model duals.ml --goal partners
vox prove duals.ml --out checked
vox verify --module duals.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/duals.cmx main.ml -o run
./run
```

The [interface](duals.mli) separates shape compatibility
from a stronger [round-trip law](duals.antt). Dropping a
message label in [the implementation](duals.ml) breaks
that law. `partners` returns exactly the peer for each
input position. Every element returned by `validate` is
true. These obligations concern descriptions of messages.

The [client](main.ml) owns the pool during the call. From
the root, `make vox-duals JOBS=4` checks [both ways of
proving compatibility](test.t), compares native objects
and runs [the finite tests](tests/native.ml) at one to
eight domains.

[Compare the two clients](../../benchmarks/programs/MAPS.md).
One keeps a peer for every input. The other checks each plan
in the worker and returns a Boolean. Both inspect every result.
