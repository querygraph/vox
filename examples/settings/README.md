# Choosing a schedule at run time

Follow [the decoder](../../GUIDE.md#can-the-caller-choose-a-schedule).
After [configuring AnTT](../../GUIDE.md#configure-antt-once), run

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/settings
vox model decoder.ml --goal decode_batch
vox prove decoder.ml --out checked
vox verify --module decoder.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/decoder.cmx main.ml -o run
./run 4 2
./run 1 64
```

Both commands print `1 - 0 ?`. [The entry points](decoder.ml)
take `~jobs` and `~grain` directly. See [their signature](decoder.mli)
and [the owner of the pool](main.ml). A nonpositive job count
fails first. A nonpositive grain fails next, even when the
input is empty.

Run `make vox-settings JOBS=4` from the repository root to
[check the installed example](test.t) and exercise
[the settings matrix](tests/native.ml).

[Measure two grain sizes](../../benchmarks/programs/SETTINGS.md).
Ask each worker to claim one code or 256 codes at a time.
Use the same executable for both measurements.
