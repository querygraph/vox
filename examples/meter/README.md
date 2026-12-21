# A button for an optional reading

Open this directory with [Vox and AnTT configured](../../GUIDE.md#build-and-run-vox).

```sh
vox check dial.ml
vox prove dial.ml --out checked
vox verify --module dial.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx checked/aurox__Parallel.cmx checked/dial.cmx main.ml -o button
./button
```

The [caller](main.ml) gets `0 42 true`, then `42`, `-1`,
`-1` and `missing`. The [interface](dial.mli) states what
one press must do and when a table read is allowed. Look at
the first guard in [the code](dial.ml). If the addition runs
inside the test itself, it can overflow even when the function
returns the expected answer.

[Break the guard in two ways](../../GUIDE.md#can-the-test-itself-overflow).
From the repository root, `make vox-meter JOBS=4` checks
the native failures, the two lookup paths and the order
of errors on a reusable pool.

[Measure the two workers](../../benchmarks/programs/METER.md).
One advances a reading. The other treats it as a key and
looks up a value when it can.
