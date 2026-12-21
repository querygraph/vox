# A row of counters

[Give the worker a rule for each position](../../GUIDE.md#what-did-each-worker-return).
With [the tools ready](../../GUIDE.md#build-and-run-vox), run these
commands in this directory.

```sh
vox prove panel.ml --out checked
vox verify --module panel.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx checked/aurox__Parallel.cmx checked/panel.cmx main.ml -o press
./press
```

The [caller](main.ml) prints `42 true true` twice. It
checks a regular increment, saturation at `max_int` and
the successor of `min_int`. Both entries in the
[interface](panel.mli) use the same result predicate.

In a copy of [the worker](panel.ml), try reading position
zero every time. A bounds check alone would let this pass.
Run `vox diagnose panel.ml --run` on your own example to
see the counter that received the wrong answer.

Run `make vox-panel JOBS=4` from the repository root for
the [installed tests](check.py).

[Compare fresh and retained workers](../../benchmarks/programs/PANEL.md).
Both versions update every counter. The same independent loop
checks the resulting arrays.
