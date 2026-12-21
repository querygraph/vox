# Check both ends of a signal

The [Guide](../../GUIDE.md#where-is-the-previous-reading) explains
why we clip both readings before subtraction. Start with the
[compiler and prover setup](../../GUIDE.md#configure-antt-once).
Put [the module](signal.ml) and [the client](main.ml) in a fresh
directory and run

```sh
vox check signal.ml
dir=$(vox build signal.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/signal.cmx" main.ml -o signal_demo &&
./signal_demo
```

From the repository root `make vox-signal JOBS=4` runs
[the installed test](check.py), including five mistakes and
a [separate walk over adjacent pairs](tests/native.ml).

[Time both directions](../../benchmarks/programs/NEIGHBORS.md).
A separate loop checks every difference. The report also
compares generating a new proof with applying a named one.
