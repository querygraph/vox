# Vox

[![Aurox leaps across the sun over San Francisco as three friends watch from the Golden Gate Bridge](cover/vox-headboard.png)](https://firstpair.org/read/vox/)

**Make OxCaml the fastest and most beautiful language in which to write verified parallel software.**

Vox checks parallel OxCaml programs with [AnTT](ANTT.md). Write the
algorithm once, prove its contract and ship ordinary native code.
Lean provides an independent check of the scheduler arithmetic.

**[Read The Vox Guide](https://firstpair.org/read/vox/)** · [Chapters](https://firstpair.org/read/vox/chapters/) · [PDF](https://firstpair.org/vox/pdf/) · [EPUB](https://firstpair.org/vox/epub/)

**[Vox 0.8.1](https://github.com/querygraph/vox/releases/tag/v0.8.1)** · [New in 0.8.0: prove a sort](https://github.com/querygraph/vox/releases/tag/v0.8.0)

**[Download Vox](https://querygraph.github.io/vox/)** ·
[VS Code extension](https://querygraph.github.io/vox/#downloads) ·
[Command line](https://querygraph.github.io/vox/#cli) ·
[Watch Vox 0.7.1 in VS Code](https://youtu.be/Qob4Z0yWqVM)

## Getting started

[![Vox 0.7.1, verified OxCaml in VS Code from scratch. Watch the video on YouTube.](https://i.ytimg.com/vi/Qob4Z0yWqVM/maxresdefault.jpg)](https://youtu.be/Qob4Z0yWqVM)

Watch [Vox 0.7.1, verified OxCaml in VS Code from scratch](https://youtu.be/Qob4Z0yWqVM).
Alexy Khrabrov, the author of Vox, sets up a Mac and checks a search
rule. The video is narrated and captioned.

[Start on a new Mac](https://firstpair.org/read/vox/#getting-started-on-a-mac).
Install OxCaml and Docker, then choose **VS Code** or **Terminal**.
The same download contains the command and the AnTT image. It works on Intel Mac, Apple Silicon with Docker’s
x86-64 emulation and Linux x86-64 with glibc. No Rattle build.

Run **Vox: Check Setup**, then **Vox: Open Volume Example**.
Click **Verify limit**. Change the last 100 to 99 and check
the unsaved edit. The code still returns a legal volume.
Vox shows the input where it returns the wrong one.
[Follow the illustrated exercise](https://firstpair.org/read/vox/#verify-a-function-in-vs-code).

[Run TypeSec from scratch](https://firstpair.org/read/vox/#typesec-from-scratch).
Use **Vox: Open TypeSec Policy** to try a small editable file.
Choose **Vox: Run TypeSec Demo** for all eleven examples.
See why a public search must hide even the existence of a match.
The editor opens the two rejected edits and an AnTT proof about
the real selector.

[Check one export in an existing library](https://firstpair.org/read/vox/#can-i-check-part-of-a-library),
[catch a deleted guarantee in CI](https://firstpair.org/read/vox/#can-ci-catch-a-deleted-contract)
or [prove two loops agree](https://firstpair.org/read/vox/#can-i-replace-a-loop-without-changing-a-single-pixel).

[Guide in this checkout](GUIDE.md#getting-started-from-a-blank-directory) ·
[Which files do I write?](ANTT.md#where-do-i-write-a-proof) ·
[Examples](#verify-a-module-of-your-own)

[Download Aurox 0.8.1](https://github.com/querygraph/vox/releases/download/v0.8.1/aurox-0.8.1.tar.gz)
for the `Aurox` library.

The [offline image](https://github.com/querygraph/vox/releases/download/v0.8.1/vox-antt-linux-amd64.tar.gz)
is also available separately for the CLI. Set `VOX_ANTT_IMAGE`
to its absolute path. Check the [release checksums](https://github.com/querygraph/vox/releases/download/v0.8.1/SHA256SUMS).
[Reproduce the downloads](https://firstpair.org/read/vox/#reproduce-a-release)
or [follow the release checks](VOX_BENCHMARKS.md#replaying-the-080-downloads).

[Run a search with two failures](GUIDE.md#when-a-full-answer-can-still-fail)
to see why a worker can stop saving results while it still has to
check the rest of its range.

[Write a proof from scratch](https://firstpair.org/read/vox/#getting-started-from-a-blank-directory)
or [run the two agents](https://firstpair.org/read/vox/#run-the-two-agents)
in [TypeSec 1.1.0](https://github.com/querygraph/typesec/releases/tag/v1.1.0).
Follow [the hidden espresso match](https://firstpair.org/read/typesec/#does-a-hidden-match-take-a-place)
from the vault into the OxCaml decision. See how
[Vermod checks the same policy](https://firstpair.org/read/vermod/#one-rule-in-two-programs)
with slean and LeanOx or Rattle and Vox.

[Measurements and raw samples](VOX_BENCHMARKS.md) · [Vox 0.7.1 · Review the Promise](https://github.com/querygraph/vox/releases/tag/v0.7.1) · [Vox 0.7.0 · Verify the Code You Have](https://github.com/querygraph/vox/releases/tag/v0.7.0) · [Vox 0.6.0 · Every Pixel in Its Place](https://github.com/querygraph/vox/releases/tag/v0.6.0) · [Vox 0.5.0 · Check the Callers](https://github.com/querygraph/vox/releases/tag/v0.5.0) · [Vox 0.4.0 · A Module of Your Own](https://github.com/querygraph/vox/releases/tag/v0.4.0) · [Vox 0.3.0 · Bounded Ranges](https://github.com/querygraph/vox/releases/tag/v0.3.0) · [Vox 0.2.0 · Verified Parallel Recall](https://github.com/querygraph/vox/releases/tag/v0.2.0) · [Vox 0.1.0 · Verified Parallel Arrays](https://github.com/querygraph/vox/releases/tag/v0.1.0)

[Why Vox? Questions from skeptics](WHY-VOX.md) · [Install and use Vox](vox/README.md) · [Design and review](DESIGN.md) · [Roadmap](ROADMAP.md) · [Plan and milestones](VERIFIED_OXCAML.md) · [Aurox](aurox/README.md) · [Proofs](vox/proofs/) · [Trust and limitations](ARCHITECTURE.md#vox)

Use the same command to try
the examples on [optional values](GUIDE.md#can-a-default-fail-when-the-value-is-present),
[direct loops](GUIDE.md#can-i-check-the-loop-i-already-have),
[comparing a worker with a loop](GUIDE.md#can-i-use-my-old-loop-as-the-specification),
[a running total](GUIDE.md#how-do-i-prove-a-running-total),
[a private counter](GUIDE.md#can-a-turnstile-count-one-person-twice),
[a private array](GUIDE.md#can-i-fill-a-private-array-safely),
[a shared predicate](GUIDE.md#can-i-write-one-guard-for-different-arrays),
[a checked replacement](GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel),
[a parallel fill](GUIDE.md#can-two-workers-fill-the-same-array),
[its settings](GUIDE.md#what-if-both-settings-are-wrong),
[a split loop](GUIDE.md#can-i-split-a-loop-without-changing-the-answer),
[a first position](GUIDE.md#which-request-was-slow-first),
[a matching item](GUIDE.md#which-offer-should-i-take),
[a batch decision](GUIDE.md#can-i-accept-this-whole-batch),
[a universal precondition](GUIDE.md#can-one-check-protect-every-worker)
and the [public caller](GUIDE.md#can-i-hide-the-precondition)
of a direct or [parallel operation](GUIDE.md#can-a-parallel-call-hide-the-precondition).
[Reuse a pool](GUIDE.md#can-a-checked-caller-reuse-my-pool)
across a sequence of validated frames. [Choose the
schedule](GUIDE.md#which-error-comes-first) while
keeping the input check first.

Already have a program? [Check a function in
place](GUIDE.md#can-i-check-one-function-in-an-existing-file)
with `[@@@vox.only limit]`. Vox follows its helpers
and tells you which code remains outside the proof.
[Keep a wider interface](GUIDE.md#can-i-check-part-of-a-library)
when your library also exports a printer or logger.
[Ask CI for a result rule](GUIDE.md#can-ci-catch-a-deleted-contract)
so a deleted contract fails the build.

[Flag a weaker rule that kept its name](GUIDE.md#has-the-promise-itself-changed)
with `--review` or **Review the rule…** in VS Code. [Try it on the TypeSec search](GUIDE.md#what-if-someone-changes-the-privacy-rule-too).

## Try it

The command is **`vox`**. From the repository root, put the
checkout’s command on your path for this shell. Activate the
[OxCaml switch](GUIDE.md#set-up-the-switch) and build the command first.

```sh
dune build --root . --profile release vox/command/vox.exe
export PATH="$PWD/_build/install/default/bin:$PATH"
vox --version
vox explain count
```

The OCaml package is `aurox` and the module is `Aurox`.
With OxCaml 5.4.0+ox and Dune 3.20 or newer, try a byte count.

```sh
(cd aurox && printf 'zoo\n' | dune exec --root . --profile release ./frequencies.exe -- -j 2 -g 1 --pooled)
```

Each line gives the byte in hex, a tab and its frequency. The
newline appears once, `o` twice and `z` once.

```text
0a	1
6f	2
7a	1
```

## Can a safe lookup return the wrong item?

[Start with a broken lookup](GUIDE.md#did-i-read-the-right-item).
Or [check two ordinary assertions](GUIDE.md#can-vox-check-my-assertions).
See why [taking an absolute value can overflow](GUIDE.md#where-is-the-previous-reading).
Write a Boolean condition in OxCaml and name it in the signature.
Vox finds an input you can paste into a test. Repair the read,
keep the condition and run the same check in CI. No handwritten
proof is needed. With [AnTT configured](GUIDE.md#configure-antt-once),
check the repaired version in this checkout.

```sh
vox check examples/lookup/lookup.ml
```

## Verify a module of your own

Vox 0.8.1 checks ordinary OxCaml files.

With the switch and [AnTT configured](GUIDE.md#configure-antt-once),
run `vox check examples/records/badge.ml`. The [file report](GUIDE.md#who-proved-what)
lists the automatic properties, the exact goal completed in
`badge.antt` and the author's independent laws.

[Which files do I write?](ANTT.md#where-do-i-write-a-proof)

| File | What you write |
| --- | --- |
| `album.ml` | Ordinary OxCaml. Mark a Boolean property with `[@@vox.check]` for cases or structural induction. |
| [Optional `album.mli`](GUIDE.md#put-a-proof-request-on-the-public-interface) | The public interface. Hide helpers and require checks or laws. |
| [Optional `album.antt`](GUIDE.md#ask-vox-for-the-individual-cases) | A proof at an exact generated type or a further law you state yourself. |

Try `vox model examples/album/album.ml --goal filled --split`.
Vox drafts the three cases with holes and suggested terms.
Only checking the completed proof establishes the theorem.

Follow [the introductory chapter](GUIDE.md#a-module-of-your-own)
or [run the complete examples](examples/programs/). For a
worked example with two proofs, run these at the checkout root.

```sh
vox model examples/data/pack.ml --goal full
vox prove examples/data/pack.ml --cases 0
```

The first command prints the statement Vox extracted from the
signature. The second checks the two
[proofs in the companion](examples/data/pack.antt). See
[the whole exercise](GUIDE.md#how-can-a-correct-proof-lose-all-the-readings)
to write those files yourself.

<details>
<summary>Commands for the other examples</summary>

```sh
vox model examples/programs/signals.ml
vox prove examples/programs/signals.ml
vox prove examples/programs/shapes.ml
vox prove examples/data/channel.ml
vox prove examples/bounds/cursor.ml
vox model examples/bounds/choice.ml --goal covered
vox prove examples/bounds/choice.ml
vox model examples/optional/lookup.ml --goal step
vox prove examples/optional/lookup.ml
vox prove examples/optional/readings.ml
vox prove examples/contracts/rate.ml
vox model examples/contracts/index.ml --goal read
vox prove examples/contracts/index.ml
vox prove examples/contracts/counts.ml
vox prove examples/records/badge.ml
vox prove examples/album/album.ml
vox model examples/pipeline/pipeline.ml --goal keeps_length
vox prove examples/pipeline/pipeline.ml
vox model examples/columns/columns.ml --goal split
vox prove examples/columns/columns.ml
vox model examples/inbox/inbox.ml --goal peek
vox prove examples/inbox/inbox.ml
vox model examples/timers/timers.ml --goal tick
vox prove examples/timers/timers.ml
vox model examples/pools/batches.ml --goal repeat
vox prove examples/pools/batches.ml
vox model examples/duals/duals.ml --goal partners
vox prove examples/duals/duals.ml
vox prove examples/teams/roster.ml --using examples/records/badge.ml
vox model examples/settings/decoder.ml --goal decode_batch
vox prove examples/settings/decoder.ml
vox model examples/sensors/gauge.ml --goal clean
vox prove examples/sensors/survey.ml --using examples/sensors/gauge.ml
vox check examples/bands/band.ml
vox check examples/quotas/quota.ml
vox check examples/inventory/bins.ml
vox check examples/pixels/rgb.ml
vox check examples/parcel/parcel.ml
vox check examples/shift/shift.ml
vox check examples/meter/dial.ml
vox check examples/panel/panel.ml
vox check examples/rows/rows.ml
vox check examples/levels/levels.ml
vox check examples/signal/signal.ml
vox check examples/defaults/config.ml
vox check examples/window/window.ml
vox check examples/limiter/limiter.ml
vox check examples/ledger/ledger.ml
vox check examples/turnstile/gate.ml
vox check examples/exposure/film.ml
vox check examples/probes/probe.ml
vox check examples/negative/negative.ml
vox check examples/words/words.ml
vox check examples/heat/heat.ml
vox check examples/edges/edges.ml
vox check examples/latency/timings.ml
vox check examples/offers/quotes.ml
vox check examples/frames/frames.ml
vox check examples/counters/counters.ml
vox check examples/intake/intake.ml
vox check examples/telemetry/telemetry.ml
vox check examples/photos/photos.ml
vox check examples/tickets/tickets.ml
vox check examples/radio/radio.ml
vox check examples/cinema/player.ml --using examples/cinema/timeline.ml
vox check examples/postage --expect 'Rate.quote requires valid ensures standard'
vox check examples/fares --summary --review Fare.ticket
vox check examples/checkout --summary --review Price.line
vox check examples/station --summary
vox prove examples/dispatch/catalog.ml --using examples/dispatch/shelf.ml
vox prove examples/dispatch/dispatch.ml --using examples/dispatch/shelf.ml
vox prove examples/parallel/samples.ml
vox prove examples/parallel/pair.ml
vox prove examples/arithmetic/window.ml
vox prove examples/arithmetic/adjust.ml
vox model examples/arithmetic/share.ml --goal indivisible
vox prove examples/arithmetic/share.ml
vox prove examples/circuit/circuit.ml --using examples/circuit/polarity.ml
```

</details>

[Which functions have proofs?](GUIDE.md#which-functions-have-proofs)
[Check all 44 modules together](examples/workbook/).
Use `vox check . --summary` to see which functions have
their own claims. Link a greenhouse controller against the
checked project.

| I want to verify | A place to start |
| --- | --- |
| A function on my own data type | [Variants and records](GUIDE.md#two-flags-with-the-same-type) and [alternatives](GUIDE.md#which-address-wins) with [guards](GUIDE.md#when-does-the-guard-run) and [optional readings](GUIDE.md#can-the-test-itself-overflow) |
| A recursive traversal | [Structural induction](GUIDE.md#can-vox-do-induction-for-me) and [composition](GUIDE.md#can-one-pass-replace-two) |
| A contract on arguments and results | [Inputs](GUIDE.md#when-is-a-call-allowed) and [outputs](GUIDE.md#what-belongs-in-the-result) |
| An array computation | [Bounds](GUIDE.md#how-far-does-a-window-reach), [scaling](GUIDE.md#which-channel-did-we-read) and [records](GUIDE.md#do-two-reads-agree) |
| A result at every position | [A panel of counters](GUIDE.md#what-did-each-worker-return) and [numbered rows](GUIDE.md#which-row-contains-this-pixel) |
| A parallel operation | [A callback](GUIDE.md#put-the-parallel-call-in-your-module), [a pool](GUIDE.md#what-happens-in-the-next-batch) and [a batch](GUIDE.md#can-one-proof-cover-a-whole-batch) |
| Several files together | [A library contract](GUIDE.md#a-proof-that-survives-a-change-of-library) and [an incremental build](GUIDE.md#which-proofs-survive-an-edit) |

<details>
<summary>Walk through the individual programs and their proofs</summary>

[Which channel did we read?](GUIDE.md#which-channel-did-we-read)
[Compute the offset of a blue pixel](examples/pixels/).
Check a literal multiplication, its result and a read
from a row that may have been cut short.

[Do two reads agree?](GUIDE.md#do-two-reads-agree)
[Pick an item from each available bin](examples/inventory/).
Prove which observations of a record in an array must match.

[What should a reservation change?](GUIDE.md#what-should-a-reservation-change)
Construct, update and [publish a quota](examples/quotas/)
with checked arithmetic and a promise to paused accounts.

[Where must an increment stop?](GUIDE.md#where-must-an-increment-stop)
Use the upper endpoint of an [immutable band](examples/bands/)
to prove that the next counter value fits.

[Which readings should we keep?](GUIDE.md#which-readings-should-we-keep)
Check [signed records](examples/sensors/) in a library
and keep each report at the right station.

[Can the caller choose a schedule?](GUIDE.md#can-the-caller-choose-a-schedule)
Run [one checked decoder](examples/settings/) with different
worker counts and grains, including invalid settings.

[How does a worker use another library?](GUIDE.md#how-does-a-worker-use-another-library)
Build [a parallel client](examples/teams/) of the badge library
with the same interface and proofs.

[Can one proof cover a whole batch?](GUIDE.md#can-one-proof-cover-a-whole-batch)
Make a [matching communication plan](examples/duals/) for
each input. Reuse a theorem about one plan in a parallel worker.

[What happens in the next batch?](GUIDE.md#what-happens-in-the-next-batch)
Give the coordinator a [reusable pool](examples/pools/). Prove the
two scheduling cases with the same four lines of AnTT.

[Can these functions share a file?](GUIDE.md#can-these-functions-share-a-file)
Check a state machine over lists and a parallel countdown over
signed integers in the [same implementation](examples/timers/timers.ml).

[When is a call allowed?](GUIDE.md#when-is-a-call-allowed)
Give a list operation a [precondition](examples/inbox/inbox.mli).
Prove every call respects it, including the ones whose answer
the caller ignores.

[What belongs in the result?](GUIDE.md#what-belongs-in-the-result)
Name a result predicate in [a signature](examples/columns/columns.mli).
Ask Vox to prove a relation between a table and both columns
of the actual result. Then add a stronger round-trip theorem.

[Can one pass replace two?](GUIDE.md#can-one-pass-replace-two)
Write [a polymorphic map](examples/pipeline/) and verify the
effect of composing two functions. Check which assumptions
the caller owes when it supplies its own callbacks.

[Can Vox do induction for me?](GUIDE.md#can-vox-do-induction-for-me)
Start with [one OxCaml file](examples/album/album.ml). Prove that
every photo album has all its tiles filled. See what it takes to
keep the right photos on the right pages.

[How can a correct proof lose all the readings?](GUIDE.md#how-can-a-correct-proof-lose-all-the-readings)
Start with two [automatic proofs](examples/data/channel.ml) for any
element type. Then [finish a proof](examples/data/pack.antt) for
lists of any length. See why a second theorem belongs in the public
[interface](examples/data/pack.mli) and how to find an actual
failing input with `vox diagnose FILE.ml --run`.

[Check an immutable record](GUIDE.md#two-flags-with-the-same-type).
Suspend a [batch of badges](examples/records/) and prove
that the owners stay in the same order, including duplicates.

[Use another team's library](GUIDE.md#what-if-another-team-owns-the-library).
Verify a catalog lookup, a stock update and a parallel batch
against [one library](examples/dispatch/). Repeat the checks
after changing just the library.

[Who has to check the input?](GUIDE.md#who-has-to-check-the-input)
Name the precondition and result test in [ordinary OxCaml](examples/contracts/rate.ml)
or on [a public interface](examples/contracts/counts.mli).
Vox verifies the definition and checks that verified callers
meet its requirements, including callers in parallel workers.

[Which reading did we get?](GUIDE.md#which-reading-did-we-get)
Distinguish an absent reading from the number zero. See why a
safe [array lookup](examples/optional/) needs a law about the
requested index. Then run a batch with both missing readings
and an integer at the limit.

[Check a signed integer step or an immutable array read](examples/bounds/).
For these operations Vox generates safety obligations on its own.
An additional [handwritten law](examples/bounds/cursor.antt)
limits how far the cursor can move. When automatic search leaves
a goal open, [finish that exact proof in AnTT](examples/bounds/#finish-an-open-goal-in-antt).
Vox generates the proposition from your `.ml` file and checks the
term you write in the adjacent `.antt` file.
[See how the cost changes](benchmarks/programs/BOUNDS.md) when
a parallel client groups those checks.

[Prove a parallel call in your own module](GUIDE.md#put-the-parallel-call-in-your-module).
The [readings example](examples/parallel/) checks what every worker
may read and return. The proof covers all admitted schedules,
including when two workers fail. Write the relation between each
input and output in AnTT, or mark a Boolean worker and ask Vox to
prove every answer true.

[Check a window into an array](GUIDE.md#how-far-does-a-window-reach)
and run a counterexample where the guard itself overflows.
Prove that two wrapping operations undo each other and
that adding a nonnegative adjustment to each reading never
lowers it. [Try both proof styles](examples/arithmetic/).

[Check two modules together](GUIDE.md#a-proof-that-survives-a-change-of-library).
A second library implementation can supply the same law and leave
the client proof unchanged. [Run both versions](examples/circuit/)
or start with an automatic check that requires only OxCaml files.
Use [`vox build`](GUIDE.md#build-the-checked-client-after-an-edit)
to link the checked objects from a build rule. See the
[measurements](benchmarks/programs/INTERFACES.md) for the costs
of a fresh proof, a repeat build and native execution.

[Rebuild the greenhouse station](GUIDE.md#which-proofs-survive-an-edit).
Run `vox check examples/station` to see the claims and handwritten
proofs for each target in manifest order. Run
`vox build examples/station --json` to see which checks Vox
reuses across an edit. A [project file](examples/station/vox.project.json)
lists the modules you want to check and their direct dependencies.
The build returns one directory of [linkable objects](examples/station/).

</details>

This path accepts a [pure subset](examples/programs/#what-the-reader-understands)
with user-defined types, pattern matching, polymorphism and structural
recursion. It generates AnTT from the same compilation that produced
the linkable native objects. You can also check the earlier
decision project below.

## Your first proof

[Start with two lines of OxCaml](GUIDE.md#getting-started-from-a-blank-directory)
and run the resulting program with `ocamlopt`. The
[Guide](GUIDE.md#finish-an-open-goal) also shows how
to complete a generated obligation by hand.

For a separate specification, [write the admission rule](GUIDE.md#a-decision-with-an-independent-rule)
in OxCaml. Express what counts as an
invitation in AnTT, then use `vox prove` to check all four cases
and a law of your own. Link the checked decision into a parallel
program. The [worked example](examples/first/) needs no Lean.

## An immutable array

```ocaml
module P = Aurox.Parallel

let squares = P.init ~jobs:8 ~grain:2 10 (fun i -> i * i)
let sum = Iarray.fold_left ( + ) 0 squares
```

The sum is 285. Jobs may finish in any order. The result stays in
index order. If several indices raise, the least index wins after the
workers finish. See the [callback and pool contract](aurox/parallel.mli).

## One proof, two schedulers

```ocaml
module Count = Aurox.Histogram.Make (Aurox.Scheduler.Pooled)

let count_s input =
  let bins = Count.count ~jobs:8 ~grain:65536 input in
  Iarray.get bins (Char.code 's')
```

Replace `Pooled` with `Fresh`. The [client proof](vox/proofs/Histogram.antt)
stays the same. Both implementations must show that the ranges cover
the input in order and that the caller sees the sequential result.
Each worker owns a private table. The coordinator merges finished tables.
The proof bounds every increment and addition by the input length.

## Which note comes first?

Ask for one visible note from a list of three. A is secret. B and C
are visible. Even if C finishes first, the answer is B.
`Aurox.Ordered.filter_map` counts visible results in input order.
The [TypeSec example](examples/typesec/) follows a pinned decision
table through the parallel search. Run `make vox-check JOBS=8` to
check why inserting a hidden match preserves every visible prefix.
The [Vermod comparison](https://firstpair.org/read/vermod/#the-first-clerk-to-finish)
explains what the two paths prove and where the caller still has work to do.

For a [verified prefix](VERIFIED_OXCAML.md#v8--verified-first-matches),
[`Aurox.First.select`](aurox/first.ml) stops at the last requested hit
in a stable list. Its decision must be pure, deterministic and total.
Run `vox explain select` in this checkout. The eager operation still
reports a failure after a full result, even with a limit of zero.

## Check the implementation

**[Who writes the proofs?](GUIDE.md#who-writes-the-proofs)** A library
author proves the contract once. A caller supplies the argument for
their callback and any new guarantees. Vox reads the supported typed
code, generates routine cases and replays the proofs. The native
executable runs without a prover.

Vox reads the typed program from the same native compilation that produced
the object. With the [OxCaml switch](VERIFIED_OXCAML.md#build-order)
installed, `make vox-check` compares the extracted scheduler arithmetic
against compiled calls, including cases near the integer limit.

With the checkout on your path and [AnTT and Lean configured](vox/README.md#tools),
run these commands from the repository root.

```sh
vox doctor
vox explain Recall.search
vox explain selection_result
make vox-check JOBS=8
```

To see a counterexample, run
`vox diagnose vox/command/test/diagnose.t/plus.ml --run`. Vox answers
with the input `max_int`, compiles the file and calls the function with
it. The compiled function returns `min_int`. See the
[editor guide](vox/README.md#editor).

To install the command and library in your opam switch, run
[`make vox-install`](vox/README.md#installation).
The current scope includes the scheduler, the string-backed reader
used by [LeanOx](LEANOX.md), the Aurox histogram, ordered selection,
bounded prefix search and the TypeSec recall client. Run `make vox-release JOBS=8` to
run every check that a release needs.

Vox is experimental. The proofs cover the extracted programs under
[explicit assumptions](ARCHITECTURE.md#vox). We trust the compiler,
the typed-tree translation and the runtime. The record decoder and
channel I/O are outside the reader proof.
