# A safe read can still be wrong

[Start from a blank directory](../../GUIDE.md#which-reading-did-we-get)
or run the example from a Vox checkout with
[AnTT configured](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/optional
vox model lookup.ml --goal step
vox prove lookup.ml --out checked
vox verify --module lookup.ml checked
vox prove cell.ml
vox prove readings.ml
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o display &&
./display
```

Expect `42, absent, absent` followed by `42`, `absent` and
`absent` on separate lines. For another proof use a fresh
output directory. Repeat `vox build . --json` to reuse the
project.

| Module | What to check |
| --- | --- |
| [lookup.ml](lookup.ml) | The result is present exactly when the index is in range. A successor exists unless the value is already at the limit. |
| [lookup.mli](lookup.mli) | Require three Boolean checks and an extra law identifying the value. Keep the helper `present` private. |
| [lookup.antt](lookup.antt) | Answer the generated goal on `step`. State and prove that `lookup` returns the element at the requested position. |
| [cell.ml](cell.ml) | Read two optional cells before learning that the indices agree. Prove that the tags and any payloads match. |
| [readings.ml](readings.ml) | Return optional answers from workers, prove the Boolean check at each position and compare with a batch that raises the first error. |

## Change the index

In a copy of `lookup.ml` change `Iarray.get xs i` to
`Iarray.get xs 0`. Leave the guard in place. `vox prove lookup.ml`
fails in `law_lookup`. Change the same copy's signature to drop
`[@@vox.law]` and remove just the `law_lookup` declaration and
proof from `lookup.antt`. The remaining properties all hold.
One of the purposes of the [installed test](check.py) is to
keep this distinction visible.

From the repository root use `make vox-optional JOBS=4`.
The tests exercise two native clients at domain capacities
1, 2, 4 and 8, compare the linkable objects with a direct build,
reject damaged proof inputs and run concrete failure cases.
See [the proof rules](../../ARCHITECTURE.md#optional-machine-values)
and [the source of the option lemmas](../../vox/choice.in).

The [boundary tests](check.py) ask for a law about the outer
tag of an `int option option`. A pure function can pass that
value through. Reading a nested option from a machine array
is outside the supported element types. For an `int option`,
a final wildcard is fine. Try `Some i -> i + 1`. Even with
a wildcard for missing values, the increment can overflow.
[Check the guard](../../GUIDE.md#can-the-test-itself-overflow)
before adding one.

[Compare building and checking the answers](../../benchmarks/programs/OPTIONS.md)
with a fresh set of workers per batch. The client compares
every optional result with a separate reference using 64-bit
arithmetic.
