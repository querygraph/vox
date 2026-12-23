# Jobs and timers

The [signature](timers.mli) asks for properties of a list
of states and of a parallel timer update. Write both sets of
[definitions](timers.ml) in the same file. The two groups do
not call one another. A [law](timers.antt) says that closing
a list of jobs twice gives the same result as doing it once.

[Set up AnTT](../../GUIDE.md#configure-antt-once) and run
from the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/timers
vox model timers.ml --goal closed
vox model timers.ml --goal tick
vox prove timers.ml --out checked
vox verify --module timers.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/timers.cmx main.ml -o run
./run
```

The [client](main.ml) prints `running, finished, finished`.
The [walkthrough](../../GUIDE.md#can-these-functions-share-a-file)
explains which calls are proved. Run `make vox-timers JOBS=4`
from the checkout root for the [installed checks](test.t).
They test an unsatisfied precondition, an invalid transition,
an unsupported call that connects both groups, a failed law
and a valid proof written in place of an automatic one.

[Time the two operations](../../benchmarks/programs/MIXED.md).
One returns the new reading for each clock. The other asks
whether each clock changed as expected. Both include the
time to start and stop workers.
