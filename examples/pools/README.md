# One pool for several batches

Start with [the walkthrough](../../GUIDE.md#what-happens-in-the-next-batch).
With [AnTT configured](../../GUIDE.md#configure-antt-once),
run from the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/pools
vox model batches.ml --goal repeat
vox prove batches.ml --out shared
vox verify --module batches.ml shared
ocamlopt.opt -O3 -I shared shared/aurox.cmx \
  shared/aurox__Parallel.cmx shared/batches.cmx main.ml -o run
./run
```

The [client](main.ml) prints `41, -, -, 0` then `42, -, -, 1`.
It owns a live pool while calling the [same workers](batches.ml)
twice. Supply the first argument in [the signature](batches.mli)
from within `Aurox.Parallel.with_pool`. Call only on the owning
coordinator, one batch at a time.

The [companion](batches.antt) uses the fresh-worker proofs to
prove the corresponding goals for retained workers. The checked
scheduler includes both schedules. Run `make vox-pools JOBS=4`
from the repository root to [test both forms](test.t), change
one worker, reproduce an overflow in a pool and exercise native
successes after exceptions at capacities 1, 2, 4 and 8.

[Measure worker lifetime](../../benchmarks/programs/POOLS.md).
Compare returning the corrected readings and checking them
inside the worker. Each pair uses the same inputs and binary.
