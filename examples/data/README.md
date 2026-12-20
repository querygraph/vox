# Keep the readings in order

[Work through the example](../../GUIDE.md#how-can-a-correct-proof-lose-all-the-readings)
from a blank directory. To run the finished version, use a Vox
checkout and the [AnTT setup](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/data
vox model channel.ml
vox prove channel.ml
vox model pack.ml --goal full --cases 0
vox prove pack.ml --cases 0 --out complete
vox verify --module pack.ml complete
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o readings &&
./readings
```

Expect `full true, values oak, oak`. Choose a new `--out` directory
for each fresh proof. A subsequent `vox build . --json` can reuse
the project.

| Claim | Question | Proof |
| --- | --- | --- |
| `Code.check_agrees` | Do the usability test and the optional value agree? | Three generated cases in [channel.ml](channel.ml) |
| `Code.check_available` | Is there a value when either input supplies one? | Four generated cases for pairs of options |
| `proof_full` | Is every element of the output present? | Induction in [pack.antt](pack.antt) on the exact [interface](pack.mli) goal |
| `law_compact` | Are all readings preserved in order, including duplicates? | An extra theorem in the same companion |

All four claims hold for any element type. The last two hold for
lists of every finite length. The [implementation](pack.ml) and
signature compile unchanged with just OxCaml. The [client](main.ml)
and [native tests](tests/native.ml) sit outside the proof.

The [installed test](check.py) also tries automatic induction
on `full` before requiring the extra law. It uses three cases.
Compare it with the two recursive calls in a
[binary tree proof](../album/).

For a concrete failure, edit only the copy sent to the compiler.
Use `--run` only with code you trust.

```sh
sed 's/None :: rest -> compact rest/None :: rest -> None :: compact rest/' pack.ml |
  vox diagnose pack.ml --stdin --run
```

V110 reports `Pack.full (None :: [])`. The native example search
tries up to 64 inputs per property with up to three layers of
constructors with fields. Type parameters use Boolean values.
It may miss a bug. The kernels check the actual proof.

Run `make vox-data JOBS=4` from the checkout root for the
[installed test](check.py). It installs traps for Lean commands,
rejects a weakened proof and a stale companion, compiles both
units directly for comparison and tests the linked program.
It also proves a deliberately faulty implementation against the
weaker contract and shows which extra theorem exposes the bug.

[Measure both modules](../../benchmarks/programs/DATA.md) as
separate programs. The parallel client checks the payload and
order of each result. Compare direct compilation with the
objects emitted by `vox prove`.
