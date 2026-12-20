# Aurox parallel arrays, ordered selection and byte histograms

`aurox` is the OCaml package. Import the module `Aurox` in code
and run **`vox`** in the shell. From this package directory, put
its command on your path. With Dune 3.20 or newer and OxCaml
5.4.0+ox you can build and run the library without a prover.

```sh
export PATH="$PWD:$PATH"
dune build --root . --profile release @install @runtest frequencies.exe
printf 'zoo\n' | _build/default/frequencies.exe -j 2 -g 1 --pooled
```

The executable prints a hexadecimal byte and its decimal count for
each nonzero bin, in byte order. The example emits 0a once, 6f twice
and 7a once. Pass a file name to read a binary file. Omitting
`--pooled` selects the fresh-domain scheduler.

## Verify your own file

Use the [Vox Guide](https://firstpair.org/read/vox/) to
[configure AnTT](https://firstpair.org/read/vox/#configure-antt-once).
With this package's `vox` on your path, start in a new directory.
Save two lines as `counter.ml`.

```ocaml
let advance i = if i < max_int then i + 1 else i
let forward i = i <= advance i [@@vox.check]
```

```sh
vox check counter.ml
vox model counter.ml --goal advance
vox prove counter.ml --out counted
vox verify --module counter.ml counted
```

The first command checks the safety of the addition and proves that
the counter never moves backwards. The second prints the precise
safety goal. To take over that proof, complete the template in
`counter.antt` and check the file again. The third command asks
both AnTT kernels for a fresh check and writes a new directory
containing sources, proofs and linkable objects. The last checks
the saved evidence offline. These commands use no Lean.

You can put proof requests in an optional `.mli` and add
other laws in `.antt`. Try [writing a proof by hand](https://firstpair.org/read/vox/#finish-an-open-goal)
or [checking a whole project](https://firstpair.org/read/vox/#which-proofs-survive-an-edit).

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
Run `vox explain init` for the claims supporting this contract.

## Keep the first visible rows

```ocaml
let first =
  Aurox.Ordered.filter_map ~jobs:3 ~grain:1 ~limit:1
    (fun x -> if x mod 2 = 0 then Some x else None)
    [: 1; 2; 4 :]
```

The answer is `[2]`. The limit counts returned values. The callback
runs on every row even when the limit is zero. Jobs and grain must
be positive, the limit nonnegative. Pass `~pool` to reuse workers.
Inserting more odd numbers anywhere keeps the answer unchanged.
For a total deterministic callback, this holds for every limit and
every insertion of suppressed rows that preserves existing decisions.
If a callback raises, the initializer's failure rule applies.

Each worker keeps at most `min limit width` decisions in a private
buffer for an interval of `width` rows. The worker scans the rest
even after the buffer fills, recording the first exception. The
caller reads completed buffers in rank order. With one row per
interval, the initializer already publishes each decision. With one
available domain the same loop builds a list directly and reverses
it once. `Parallel.capacity` is the scheduler's upper bound on
participating domains.

Run `vox explain bounded_ranges` for the precise statement. See the
[TypeSec example](https://github.com/querygraph/vox/tree/main/examples/typesec)
for a disclosure policy that makes this order of operations matter.

## Stop after the last requested hit

If every decision returns normally and has no effects, use an
already ordered list and stop as soon as the answer is complete.

```ocaml
let two =
  Aurox.First.select ~limit:2
    (fun n -> if n mod 2 = 0 then Some n else None)
    [1; 4; 3; 4; 6]
```

The answer is `[4; 4]`. Both occurrences count. The traversal skips
6 and a zero limit skips the entire input. A negative limit raises
`Invalid_argument` before any call. Keep the list and everything
the decision reads stable. Use `Ordered.filter_map` when failures
from later rows must reach the caller. Run `vox explain select` for
the contract and `vox explain visit_minimal` for its stopping rule.

## Keep an immutable revision

```ocaml
module S = Aurox.Snapshot

let store = S.create [1; 4; 6]
let old = S.acquire store
let changed = S.publish store ~seen:old [1; 6]
let stale = S.publish store ~seen:old [1; 5]
let before = S.read old
let after = S.read (S.acquire store)
```

Here `changed` is true, `stale` is false, `before` is still
`[1; 4; 6]` and `after` is `[1; 6]`. A successful replacement always
gets a fresh identity, even if the value is equal. Keep the entire
value immutable. To retry after a conflict, acquire a new view and
compute the update again. Keep side effects out of the retry.
A retained view keeps its data alive. Release old views when done.

Run `vox explain Snapshot.publish` for the atomicity assumptions
and `vox explain snapshot_select` for what the list reader observes.

## Ask several questions of one list

```ocaml
let grouped () =
  let store = Aurox.Snapshot.create [1; 4; 3; 4; 6] in
  let view = Aurox.Snapshot.acquire store in
  let even x = if x mod 2 = 0 then Some x else None in
  let odd x = if x mod 2 = 1 then Some x else None in
  Aurox.Parallel.with_pool (fun pool ->
    Aurox.First.batch ~pool ~jobs:2 ~grain:1 view
      [: (2, even); (1, odd); (0, even) :])
```

The answers are `[: [4; 4]; [1]; [] :]` even if the last search
finishes first. Each pair carries its own nonnegative limit and a
pure, total decision. Jobs and grain divide the requests among the
workers. Grain counts requests. Omit `~pool` for a fresh run or
set `~jobs:1` for inline execution. Keep authority, logging and
access to mutable data on the caller. Run `vox explain First.batch`
for the proof names.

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

For repeated inputs, keep one pool open around the whole sequence.

```ocaml
let frequencies strings =
  Aurox.Parallel.with_pool (fun pool ->
    List.map (Aurox.Histogram.count_with_pool ~pool ~jobs:8 ~grain:65536)
      strings)
```

`Pooled.count` owns one pool per call. `count_with_pool` takes a pool
from the caller. Both create a fresh table for every range. Inspect
the batch proof with `vox explain count_on_pool`.

## Replay

The [Vox tools](https://github.com/querygraph/vox/blob/main/vox/README.md)
check this project with AnTT. From the Aurox package directory, run

```sh
vox doctor
vox explain count
vox check -j 8
vox verify
```

You can also use `dune build --root . @aurox`. This checks the typed signature,
both native implementations, the compiled functor, its applications,
ordered selection, negative cases and the proofs. The source tree links `parallel.ml` to
the single scheduler implementation. Use `make vox-package` at the Vox root to
materialize it and bundle the verifier for a standalone installation. No LeanOx library is linked.

This package checks 101 AnTT claims. The [Vox checkout](https://github.com/querygraph/vox)
also checks a [TypeSec search](https://github.com/querygraph/vox/tree/main/examples/typesec)
that supplies a concrete decision function for `Ordered.filter_map`.
Run `vox explain packed_prefix` here for the collector's guarantee.
Use `vox explain range_hidden` at the Vox root for the policy-specific result.

Read [the assumptions](https://github.com/querygraph/vox/blob/main/ARCHITECTURE.md#aurox-histogram) before
using the result. Verification covers the extracted operations on the
supported target. The compiler, translations and runtime are trusted.
