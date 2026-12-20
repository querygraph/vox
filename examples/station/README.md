# A greenhouse station

Read [Which proofs survive an edit?](../../GUIDE.md#which-proofs-survive-an-edit).
From the development checkout, [set up AnTT](../../GUIDE.md#configure-antt-once)
and put Vox on your path. Start here to run the complete test
with an installed package.

```sh
export PATH="$PWD/aurox:$PATH"
make vox-station JOBS=4
```

## Check the project

```sh
cd examples/station
vox check . -j 4
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o station &&
./station
```

Expect `hot true, fan true, lamp true`.
The [manifest](vox.project.json) lists three checked roots.
Look under both `fan.ml` and `lamp.ml` for the same proof
in `wire.antt`. The sensor has its own properties and
scheduler claims. `main.ml` is an ordinary caller outside
the proof. Checking, building and verifying all use the same
local results.

| Target | Reads | What it proves |
| --- | --- | --- |
| [fan.ml](fan.ml) | [Wire](wire.mli) | Follow the decision in automatic mode, always run in override |
| [lamp.ml](lamp.ml) | [Wire](wire.mli) | A high reading or a fault always lights the lamp |
| [sensor.ml](sensor.ml) | Immutable readings | Safe parallel reads, ordered results and monotonicity of the threshold test |

The [wire](wire.ml) inverts the bit on the way out and on the
way back. Its [law](wire.antt) allows us to replace it with the
identity. The native [main](main.ml) and [tests](tests/native.ml)
use all four modules. They are outside the checked roots.

## Change one file

Run `vox build . --json` again. Inspect `built`, `reused`, the
per-module `claims` and `link`. Edit `wire.ml` to contain
`let level (bit : bool) = bit`. Now `vox verify --project .`
should report V304. Run the build again. It will recheck the fan
and lamp. The sensor result remains usable. Reverting that edit
can bring back all three original results from the local store.

A change to the contents of the driver, proof tools or compiler
invalidates the corresponding cache keys on the next build. To
obtain fresh evidence independently, give `--out` a new directory
and verify the printed path explicitly. Use only a store you trust.
An offline check assumes the integrity of that store and its
original host.

The [installed test](check.py) exercises both wiring conventions,
new and reused proofs, a failed rebuild, removed inputs and damaged
evidence. It also links with a path containing spaces. The native
tests cover empty arrays, grain boundaries and signed limits at
capacities 1, 2, 4 and 8.

[Compare an edit to the lamp with an edit to the wire](../../benchmarks/programs/PROJECTS.md).
Use a new local store for each clean run. The experiment also
measures an unchanged build and offline verification.
