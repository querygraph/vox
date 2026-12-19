# Aurox parallel arrays and byte histograms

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

## Build an array and reuse workers

```ocaml
module P = Aurox.Parallel

let sum =
  P.with_pool (fun pool ->
    let squares = P.init ~pool ~jobs:8 ~grain:2 10 (fun i -> i * i) in
    let next = P.init ~pool ~jobs:8 ~grain:2 10 (fun i ->
      Iarray.get squares i + 1) in
    Iarray.fold_left ( + ) 0 next)
```

The first batch builds the squares in index order. The second reads
that immutable array. The sum is 295. To run one batch on fresh domains,
omit `~pool`. Each callback must be deterministic and terminate.
It can read shared immutable data, use private scratch, return a value
or raise. The least failing index determines the exception. Later
indices may still run. Never rely on callback execution order.

The [pool handle](parallel.mli) is abstract. Only the coordinator
inside `with_pool` may submit work to it, one batch at a time. Keep
the handle in that scope. The type hides its representation, while
the caller is responsible for its lifetime and exclusive use.
Run `./vox explain init` for the claims supporting this contract.

## The histogram contract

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
implementation must prove [MapRanges](https://github.com/querygraph/vox/blob/main/vox/proofs/Ranges.antt).
A callback may read shared immutable input and mutate its own scratch
until it hands off the result. It must terminate and have no other
observable effects. The coordinator reduces the returned tables in order.

## Replay

The [Vox tools](https://github.com/querygraph/vox/blob/main/vox/README.md)
check this project with AnTT. From the Aurox package directory, run

```sh
./vox doctor
./vox explain count
./vox check -j 8
./vox verify
```

You can also use `dune build --root . @aurox`. This checks the typed signature,
both native implementations, the compiled functor, its applications,
negative cases and the proof. The source tree links `parallel.ml` to
the single scheduler implementation. Use `make vox-package` at the Vox root to
materialize it and bundle the verifier for a standalone installation. No LeanOx library is linked.

Read [the assumptions](https://github.com/querygraph/vox/blob/main/ARCHITECTURE.md#aurox-histogram) before
using the result. Verification covers the extracted operations on the
supported target. The compiler, translations and runtime are trusted.
