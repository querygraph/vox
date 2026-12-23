# Advance within a band

[Start from a blank directory](../../GUIDE.md#where-must-an-increment-stop),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/bands
vox model band.ml --goal next
vox check band.ml
dir=$(vox build band.ml -j 4) &&
vox verify --module band.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/band.cmx" main.ml -o step &&
./step
```

```text
7 9 10 11 11
```

The field `stop` in [Band](band.ml) bounds every executed
increment. The result contract in [the interface](band.mli)
uses the same guard as the implementation. An
[independent proof](band.antt) specifies the behavior of
an inactive band. Remove `r.active &&` to see why it matters.

Restore the program, change the upper bound from `<` to `<=`
and run `vox diagnose band.ml --run`. The addition can now
overflow. From the repository root, `make vox-bands JOBS=4`
replays this bug inside a worker. It checks the original
program under 162 bands and four domain capacities.

[Measure both entry points](../../benchmarks/programs/BANDS.md).
Every worker uses the same band to decide whether to advance
the counters in its piece of the array.
