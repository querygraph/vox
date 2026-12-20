# Who has to check the input?

Follow the [Guide](../../GUIDE.md#who-has-to-check-the-input)
from an empty directory, or use a Vox checkout after
[setting up AnTT](../../GUIDE.md#configure-antt-once).

```sh
export PATH="$PWD/aurox:$PATH"
cd examples/contracts
vox prove rate.ml
vox model index.ml --goal read
vox prove index.ml
vox prove counts.ml
dir=$(vox build . -j 4) &&
vox verify --project . "$dir" &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o count &&
./count
```

Expect `32`. `vox build . --json` lists the named predicates for
each checked unit. See the [translation](../../ARCHITECTURE.md#named-preconditions-and-postconditions).

| Who makes the promise? | Where? |
| --- | --- |
| A caller of `step` establishes `room`. The result satisfies `advanced`. | [rate.ml](rate.ml) |
| A caller of `read` establishes `valid`. A caller of `find` may pass any integer. | [index.mli](index.mli) and [index.ml](index.ml) |
| An author supplies the exact conditional proof on a polymorphic read. | [index.antt](index.antt) |
| Every worker establishes `valid`. The read must satisfy `selected`. | [counts.mli](counts.mli) and [counts.ml](counts.ml) |

## Try three failures

In a copy of the example make one change at a time. Run
`vox diagnose rate.ml --run` or `vox diagnose counts.ml --run`
and restore the affected file before the next change.

1. Replace the body of `saturate` with `step x`. The call at
   `max_int` violates `room`.
2. Replace `x + 1` with `x` in `step`. The output fails `advanced`.
3. Read index zero in `Counts.read`. The precondition makes this
   safe. The postcondition catches a caller asking for a different
   value.

The executable keeps the ordinary OxCaml behavior. These checks
do not insert runtime guards. The handwritten client in
[main.ml](main.ml) is outside the proof boundary. Calling an
operation on an input it excludes can still raise or wrap.

From the repository root run `make vox-contracts JOBS=4`. The
[installed test](check.py) also checks proof changes, compares
native objects with a direct build and runs [a second client](tests/native.ml)
with domain capacities 1, 2, 4 and 8.

[Compare both workers](../../benchmarks/programs/CONTRACTS.md)
on 262,144 inputs. One client compares the returned values with
the original array. The other receives a Boolean at every
position and checks that all are true.
