# What can an assertion guarantee?

Follow [the exercise](../../GUIDE.md#can-vox-check-my-assertions).
Check the ordinary [implementation](levels.ml). Use a fresh
directory containing it and [the client](main.ml) with the
[proof tools configured](../../GUIDE.md#configure-antt-once).

```sh
vox check levels.ml
dir=$(vox build levels.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" "$dir/aurox__Parallel.cmx" \
  "$dir/levels.cmx" main.ml -o levels_demo &&
./levels_demo
```

The two rows contain clamped brightness levels and their
complements. A wrong implementation can stay in range and
return two identical rows.

Run `make vox-levels JOBS=4` from the checkout to try the
[installed examples](check.py). The [native client](tests/native.ml)
checks the exact results on inputs including both machine
extremes.

[Measure both operations](../../benchmarks/programs/ASSERTIONS.md).
The source still has its assertions. The independent client
compares all the actual brightness values.
