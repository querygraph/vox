# Aurox byte histograms

Aurox is the Vox ecosystem. Its first library is an ordinary OxCaml
package. It has its own Dune project and runs without a prover.
From this directory, with Dune 3.20 or newer and OxCaml 5.4.0+ox on PATH,

```sh
dune build --root . --profile release @install @runtest frequencies.exe
printf 'zoo\n' | _build/default/frequencies.exe -j 2 -g 1 --pooled
```

The executable prints a hexadecimal byte and its decimal count for
each nonzero bin, in byte order. The example emits 0a once, 6f twice
and 7a once. Pass a file name to read a binary file. Omitting
`--pooled` selects the fresh-domain scheduler.

## The contract

[Histogram.Make](histogram.ml) takes one argument satisfying
[Scheduler.S](scheduler.mli). Its `count ~jobs ~grain input` returns a
256-element immutable array. Element `k` counts exactly the bytes of
`input` with code `k`. Both arguments must be positive, the input length
must fit an array and the runtime must have space for a table per range.
The default CLI grain is 65,536 bytes. The CLI reads the input into
memory. The proof starts at the string.

```ocaml
module Count = Aurox.Histogram.Make (Aurox.Scheduler.Pooled)
let count_s input =
  let counts = Count.count ~jobs:8 ~grain:65536 input in
  Iarray.get counts (Char.code 's')
```

Substitute `Aurox.Scheduler.Fresh` at the application site to change
the scheduler. Both instances in the library share the same client
proof. The ML type alone cannot ensure coverage or publication. A new
implementation must prove [MapRanges](../vox/proofs/Ranges.antt).
A callback may read shared immutable input and mutate its own scratch
until it hands off the result. It must terminate and have no other
observable effects. The coordinator reduces the returned tables in order.

## Replay

From the repository root, configure the [Vox tools](../VERIFIED_OXCAML.md#v1--check-one-implementation-twice)
and run `make vox-histogram JOBS=8`. This checks the typed signature,
both native implementations, the compiled functor, its applications,
negative cases and the proof. The source tree links `parallel.ml` to
the single scheduler implementation. To copy the project alone,
dereference that link. No LeanOx library is linked.

Read [the assumptions](../ARCHITECTURE.md#aurox-histogram) before
using the result. Verification covers the extracted operations on the
supported target. The compiler, translations and runtime are trusted.
