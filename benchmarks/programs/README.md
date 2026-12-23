# What does it cost to check a new module?

The programs in [the Guide](../../GUIDE.md#a-module-of-your-own)
use ordinary OxCaml. This experiment measures both sides of the
boundary. During development, how long do you wait for a model
and a checked proof? In production, does the executable pay for
that proof?

[How long after I change a call?](EDITOR.md)
follows six checks of the same function in a single editor
session. Change the caller, change the implementation,
break the contract and fix the mistake.

[How much time do two kinds of proof take?](DATA.md)
checks a channel with generated cases and a list processor with
two hand proofs. [Read the protocol](PROTOCOL.md) to interpret
the timing, instruction and allocation columns.

[How expensive is a missing reading?](OPTIONS.md)
compares returning an optional answer with checking that answer
for each input. Both workers run on the same array.

[What does a caller pay for an array contract?](CONTRACTS.md)
follows an indexed read from its signature through a parallel
batch. Compare returning the readings with checking the answers.

[How much does a checked call across files cost?](IMPORTS.md)
follows a reservation from a worker into a stock library.
Compare a remaining count with the Boolean check on that count.

[What is the cost of a functional record update?](RECORDS.md)
measures two clients of the same module. One checks every field
of a suspended badge and the other asks who can still enter.

[Does the shape of an album matter?](INDUCTION.md)
keeps every tile in the same position but changes the
depth from eight to 255. One induction covers both shapes.

[Can a single pass replace two maps?](FUSION.md)
compares a composed function with an intermediate list.
Both programs receive the same callbacks, and a law
relates the results at three arbitrary types.

[What does it cost to keep two columns aligned?](COLUMNS.md)
Compare two lists with the original table or reconstruct the
rows first. Both clients rely on the same checked object.

[What does a precondition cost at the caller?](DOMAINS.md)
Take the first message of each nonempty suffix or map `Some`
over the input. Both transformations keep every message in order.

[What does it cost to check two kinds of code together?](MIXED.md)
Build a single object with job transitions and timers. Compare
updating the clocks with checking how they changed.

[How much does reusing the workers save?](POOLS.md)
Correct optional readings and check the result. Alternate
fresh and retained workers doing identical work.

[What does a plan cost in parallel?](MAPS.md)
Construct a peer for each communication plan. Return the
whole peer or check the shape before returning a Boolean.

[Can the parallel client reuse the badge library?](ROSTER.md)
Freeze the badges on each team. Keep the updated lists or
ask each worker whether the badges have been suspended.

[How much work should a worker claim at once?](SETTINGS.md)
Use one binary to decode a batch with a grain of one or 256.
Check every result for both choices.

[What does correcting signed levels cost?](SENSORS.md)
Return the new measurement or check its sign in the worker.
Both clients use a library that keeps the station identifier.

[A range for the whole batch](BANDS.md)
Use an immutable record to justify a safe increment. Ask every
worker for a value or for a check of that value.

[What does it cost to return a new record?](QUOTAS.md)
Open a quota and ask for the first reservation. Return every
field of the new account or check it in the worker.

[Two reads of one record](BINS.md)
Can the client keep the edited bins or leave the answer
check with each worker?

[The cost of reading a color channel](PIXELS.md)
Compare gathering the blue component with checking the
calculated offset.

[How long does a project check take?](WORKBOOK.md)
Check 44 Guide modules, open the saved proof, edit one
provider's proof and see what the callers reuse.

[Can 44 targets share one reader?](PREPARATION.md)
Alternate the same project on two versions of the driver.
Check native products and proof statements before comparing
cold builds, edits, reuse and offline verification.

[Does an audit need the whole source tree in memory?](INPUTS.md)
Measure the cost of identifying those files one at a time
when checking saved evidence.

[What happens when eight proofs reread the compiler?](TOOLCHAIN.md)
Keep the checks on every file. Share a buffer across the
files each worker reads before publishing a new proof.

[Can a pattern save an allocation?](STAMPING.md)
Return a stamped parcel using an alias or create a new
stamped value. Check the address in both cases.

[When can a scan stop early?](GUARDS.md)
Select the first eligible job or collect the entire list
before choosing. Both give the same answer.

[The cost of a guarded reading](METER.md)
A reading can be absent or carry an integer. Compare updating
it with fetching a value from a second array.

[What does a promise about every result cost?](PANEL.md)
Advance each counter unless it has reached the largest
machine value. Run the same operation on two schedules.

[How much does a pixel cost?](ROWS.md)
Port the row-number contract from Rattle. Fill a new array
or look up a color using the computed row.

[Can I verify the assertions already in my code?](ASSERTIONS.md)
Run a brightness adjustment and its complement. Keep ordinary
assertions in the verified native program.

[What does each neighbor cost?](NEIGHBORS.md)
Clip readings before taking an absolute difference. Compare
previous and next positions and measure the cost of proving
a bound once for all the calls.

[When does the default run?](DEFAULTS.md)
Compare a call to `Option.value` and a match on a configuration
table. Give both workers the same precomputed default and the
same contract about each answer.

[What does it cost to return an answer in order?](SLOTS.md)
Measure two versions of the same runtime on the same four
checked functions. Add six native probes for uneven work,
one-element chunks, result types and exceptions.

[Where does the window start?](WINDOW.md)
Use the same promise for a direct `Iarray.mapi`, an
`Iarray.init` with an explicit read and a pooled batch.
Compare all three on 262,144 signed readings.

[Do all the samples agree?](LIMITER.md)
Check a parallel limiter and its audit log against two
direct loops. Compare limiting samples in a pool with a
fresh batch that returns optional readings.

[Does a total fit at every step?](LEDGER.md)
Check two folds and run them on independent accounts.
Separate the checked scalar functions from the scheduler
used by the benchmark.

[Can a bounded counter admit two people at once?](TURNSTILE.md)
Prove the same transition rule on a private counter and a
left fold. Compare both on one million events.

[Can subtraction turn black to white?](EXPOSURE.md)
Check each pixel with a private array and an immutable map.
Measure the final copy on the same native workload.

[Which array did I check?](PROBES.md)
Use one predicate on readings and switches, then compare
two workloads with different availability.

[Can I remove the copy?](NEGATIVE.md)
Compare a loop that fills a new array, a direct map and
a worker pool with the same result at every position.

[Who owns the next word?](WORDS.md)
Let workers read the end of a neighboring range. Compare
writing to the same private array with returning each answer.

[Should the grain be a parameter?](HEAT.md)
Compare a parallel temperature scan with literal settings
and one that gets the same values from the caller.

[Does splitting the loop help?](EDGES.md)
Check a parallel fill against an ordinary map and another
against a sequential fill. Time each against the reference
named in its contract.

[Where does the search stop?](LATENCY.md)
Each request history has 1,024 entries. Time a first
match among the first eight and a batch that must
inspect every position.

[Price or position?](OFFERS.md)
Compare two ways to retrieve a price and check the final
answer. Use empty queues, earlier and later hits, repeated
prices and no affordable offer.

[All good or any bad?](FRAMES.md)
Compare two forms of validation over identical batches
with early, late and absent stops.

[How often should I validate the counters?](COUNTERS.md)
Run the same validated increment directly and with a pool.
Compare validation before reuse and before every call.

[What if the last item is missing?](INTAKE.md)
Compare successful admission and late rejection
in a checked public interface.

[How much does it cost to reject a batch?](TELEMETRY.md)
Run a whole validated operation through an ordinary loop
and a fresh parallel call. A rejected batch has no output
array.

[Can a pool earn its keep?](PHOTOS.md)
Compare new and reused workers on the same images.
Both calls validate their input and preserve pixel order.

[What if both settings are bad?](TICKETS.md)
Verify a decision with two scheduler parameters.
Compare small and large chunks in the same call.

[Can I check the volume control alone?](RADIO.md)
Run a single executable with two distributions of
requests. Compare the verified result at every position.

[What happens at the last frame?](CINEMA.md)
Verify the player and its library. Compare a full set
of valid frame requests with a mix of valid and
invalid positions.

[Do invalid baskets cost less?](POSTAGE.md)
Check the free shipping rule in the library and the
cart. Compare two distributions of order values.

[Does it cost more to check the promise itself?](FARES.md)
Compare asking for a rule by name with requiring its
reviewed definition. Time ages on both sides of a price.

[How much does a shared proof change the wait?](PROJECTS.md)
compares a clean project build, a repeat, two edits and an
offline check with a common set of statements and objects.

[What does a private edit cost under three layers?](LAYERS.md)
Time a project where callers keep their proofs, and one
where the rule at the bottom changes.

See also [two modules, three theorems, one native program](INTERFACES.md)
for the cost of checking library calls, reusing a build and
running both implementations with a parallel client.
[How much work per result?](BOUNDS.md) compares publishing one
Boolean per cursor position with checking 256 positions at once.

[How much work should a worker do?](CALLBACKS.md) times a checked
callback with fresh workers, including the first failure.

[What is the cost of checked signed arithmetic?](ARITHMETIC.md)
compares saturating an array of readings with checking that the
adjusted value never decreases for a nonnegative correction.

## From edit to result

[Raw Mac runs](data/check-mac.json) · [Raw Linux runs](data/check-linux.json)

Build two versions of the **reader** from the same sources.
Both read the same native compiler's typed tree. The native reader
links the compiler frontend into a ~30 MB executable. A bytecode
build with debug information increased that to ~123 MB. Using
`-no-g` for the bytecode reader brings it down to ~6.9 MB. Keep
the bytecode reader without debug information on the authoring path.
The library capture still uses its native inspector. These choices
affect the tool used to read a program. Both use the same
`ocamlopt.opt -O3 -bin-annot` to compile the application.

Each version gets six fresh builds in alternating order. The
[driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/check_cost.py) compares the complete typed capture and
model for [signals.ml](../../examples/programs/signals.ml).
For `prove`, compare both generated modules, the capture identity,
target bindings and actual statements from the checked objects.
Each replay must pass both AnTT kernels with no axioms.

Minimum / median elapsed seconds per invocation. The last four
columns are median within-round ratios of bytecode to native for
elapsed time, process CPU time, peak RSS and retired instructions.

| Host | Command | Native | Bytecode | Time | CPU | Peak | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | model | 6.87 / 7.04 | 3.38 / 3.54 | .507 | .382 | .567 | .994 |
| Mac | prove | 10.08 / 10.22 | 6.76 / 6.83 | .671 | .399 | .693 | .993 |
| Linux | model | 7.90 / 7.96 | 3.44 / 3.48 | .436 | .395 | .740 | — |
| Linux | prove | 10.98 / 11.08 | 6.46 / 6.50 | .587 | .523 | .781 | — |

The two hosts share a physical Xeon. Linux runs in an eight-vCPU VM.
They ran at separate times. Mac invokes AnTT in that VM. CPU and
memory figures from the Mac process tree omit the work inside the
VM. The time command's instruction counter has limited coverage of
child processes. Only elapsed time covers waiting for every phase.
These development runs used driver input fingerprint `b08a9c41f600…`,
before the subsequent interface digest and offline result checks.
Repeat measurements when changing the driver.

## Run the native application

[Raw Mac runs](data/trees-mac.json) · [Raw Linux runs](data/trees-linux.json)

Compile [shapes.ml](../../examples/programs/shapes.ml), check the
two user laws and verify the result offline. In a separate directory
compile the same source with the same flags directly. On each host
the `.cmi`, `.cmx` and `.o` files were **byte-identical**. The object
comparison answers the runtime overhead question for this example.
The proof tools are absent from the link. The measurements below
compare execution plans for that one checked object.

The [client](forest.ml) constructs 1,024 distinct binary trees of
depth eight. Mirror each tree. Independently compare every leaf and
branch to the input, visiting the opposite children. An incorrect
answer aborts the run. Every timed operation includes this check
of 523,264 nodes. The theorem about mirroring twice alone would
also hold for a function that returned the input unchanged.

Use `Iarray.init` as the serial reference. The other plans run
`Aurox.Parallel.init` with grain eight, with a standing pool for two
or more domains. Twelve rounds each rotate the first variant between
pairs, reversing order on the second run. Each measurement includes
24 batches after warmup and major collection. Each allocation
profile runs one batch in a separate process, including pool creation.
Time, CPU and instructions compare with the direct serial reference
in the same round. Elapsed and CPU columns are milliseconds per
batch. RSS is the median process peak, including setup.

| Host | Domains | Min / median | CPU | Bytes allocated | MiB | Time ratio | CPU ratio | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | Serial | 2.840 / 3.119 | 3.118 | 6,275,080 | 20.5 | 1 | 1 | 1 |
| Mac | 1 | 2.784 / 3.234 | 3.233 | 6,275,080 | 20.5 | 1.004 | 1.004 | 1.000 |
| Mac | 2 | 1.476 / 1.575 | 3.091 | 6,301,208 | 29.4 | .512 | 1.006 | 1.206 |
| Mac | 4 | .884 / .912 | 3.441 | 6,302,728 | 43.1 | .293 | 1.104 | 1.416 |
| Mac | 8 | .601 / .608 | 4.226 | 6,305,768 | 58.1 | .197 | 1.366 | 2.166 |
| Linux | Serial | 3.509 / 3.808 | 3.807 | 6,275,080 | 22.5 | 1 | 1 | — |
| Linux | 1 | 3.694 / 3.866 | 3.864 | 6,275,080 | 22.5 | 1.020 | 1.021 | — |
| Linux | 2 | 2.014 / 2.179 | 4.034 | 6,301,208 | 31.2 | .569 | 1.082 | — |
| Linux | 4 | 1.312 / 1.445 | 4.568 | 6,302,728 | 45.4 | .377 | 1.197 | — |
| Linux | 8 | 1.722 / 2.006 | 5.958 | 6,305,768 | 58.9 | .545 | 1.562 | — |

Eight domains on Mac and four on the VM minimize the observed
median. The Mac's eight-domain run uses 37% more paired CPU time
and almost triples the process peak relative to serial. The
extra domains are a tradeoff for latency. Change the size, grain,
memory budget or hardware and the choice can change too.

## Repeat

Use the [compiler and AnTT setup](../../GUIDE.md#build-and-run-vox)
and install the Aurox version from the same checkout. Run from
its root. For a historical comparison use the source revision
and package recorded with that measurement. The measurements
through V21 used Aurox 0.3.0.
Both scripts refuse existing destinations.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox" LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-cost.XXXXXXXX")
python3 -B benchmarks/programs/check_cost.py "$out/check.json"
python3 -B benchmarks/programs/trees.py "$out/trees.json"
```
