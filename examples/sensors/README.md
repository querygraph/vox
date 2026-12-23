# Signed readings

[Write this program from scratch](../../GUIDE.md#which-readings-should-we-keep).
First [configure AnTT](../../GUIDE.md#configure-antt-once).
Start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/sensors
vox model gauge.ml --goal clean
vox prove gauge.ml --out gauge-proof
dir=$(vox build survey.ml --using gauge.ml -j 4) &&
vox verify --module survey.ml --using gauge.ml "$dir" &&
ocamlopt.opt -O3 -I "$dir" "$dir/aurox.cmx" \
  "$dir/aurox__Parallel.cmx" "$dir/gauge.cmx" \
  "$dir/survey.cmx" main.ml -o show &&
./show
```

```text
9 0
7 25
```

[Gauge](gauge.ml) returns a level of at least zero. Vox
checks this for all signed values. [The additional law](gauge.antt)
keeps the right station and the exact positive values.
[Survey](survey.ml) runs the report or checks it at every
position. The caller owns the pool and chooses the schedule.

Replace `else x` by `else { x with level = 0 }`. Recheck the
library. The Boolean property still holds. The law fails.
Restore the original, change `<` to `>` and ask for
`vox diagnose gauge.ml --run`. Find a negative measurement
in the native counterexample.

From the repository root, run `make vox-sensors JOBS=4` to
compare both native units with independent compilation and
check identical answers at four capacities.

[Measure the two clients](../../benchmarks/programs/SENSORS.md).
One returns the full reading. The other checks the sign of
the result before returning a Boolean.
