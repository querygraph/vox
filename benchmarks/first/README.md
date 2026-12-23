# Measuring first matches

[Results and recommendation](RESULTS.md) · [V8 plan](../../VERIFIED_OXCAML.md#v8--verified-first-matches)

How much work remains once the caller has eight answers? What
does a ranking cost the writer? Compare the actual vault, then
remove everything up to selection to isolate the parallel part.

## Reproduce a run

Start at the Vox repository root. Use the [OxCaml and AnTT
setup](../../GUIDE.md#build-and-run-vox) and make the **released**
Aurox 0.3.0, TypeSec 1.1.0, typesec.memory 1.1.0 and typesec.vox
1.1.0 visible through findlib. Keep the new code in the checkout.
The [linker](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/first/compile_trial.py) checks versions and hashes archives.
It builds two independent binaries. The candidate links the actual
object files in the checkout's verified bundle. See the [TypeSec
instructions](../../examples/typesec/) for the optional dependency.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export LEANOX_MAX_DOMAINS=8
vox check -j 8
vox verify
make vox-vault
export PYTHONPATH="$PWD/vox"
out=$(mktemp -d "${TMPDIR:-/tmp}/first-run.XXXXXXXX")
python3 -B benchmarks/first/measure.py "$out/run.json" --rounds 12
python3 -B benchmarks/first/report.py "$out/run.json" > "$out/run.csv"
```

Run on a quiet system with eight available domains. macOS uses
`/usr/bin/time -l`. Linux needs GNU time at `/usr/bin/time`.
An existing destination or partial run stops collection. Every
25 trials a new partial file records progress. Verify the saved
runs without rebuilding the native libraries or running AnTT.

```sh
set -eu
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/first/test_report.py
for host in macos linux; do
  base=benchmarks/first/data/$host
  python3 -B benchmarks/first/report.py "$base.json.gz" | cmp - "$base.csv"
done
```

The reporter checks the measured source fingerprints, package
versions, profile matrix, trial order and operation counts. Use
the revision that recorded the run. The data includes the
compiler, executable, archive and proof bundle identities. These
are observations from two machines sharing one physical host.
The recordings do not independently establish the provenance of
those binaries. Rebuild to check the current sources.

## What runs

The [fixture](ground.ml) fills one memory space with 8,192 records.
Every match contains the same text. The order is newest first.
Dense data is public. Sparse data has one public entry in every
128, starting with the newest. Hidden data is secret. Expired
data is public with a deadline in the past. A miss asks for a
different word. Each batch fixes one reader, one query and one
ceiling. A single request asks for eight entries. A batch of
width 16 asks for 16, then 15, all the way down to one. That
deliberately gives the serial prefix cache a good case.

| Reader | Store and selection |
| --- | --- |
| `plain` | Installed TypeSec vault and its ordinary in-memory store |
| `released` | Installed TypeSec Vox adapter with grain 512. Inline or a warm eight-domain pool |
| `first` | The original store with the new direct stopping selector |
| `ranked` | Two persistent maps published together. Each request obtains its own ranking and stops at the requested hit |
| `direct` | Share one physical ranked query. Determine facts again on demand for each authorized request |
| `reuse` | As above, but reuse shorter prefixes at equal clearance if the ranking has no expiration deadlines |
| `group` | Pause authorized vault calls, project facts once where possible, search requests at grain one, then resume and audit in order |

The [released](released.ml) and [development](current.ml)
executables check the same full replies and audit counts inside
the timing harness. An independent pattern fixes the expected
IDs. Setup also obtains the complete reference reply with the
ordinary TypeSec vault against the store being measured. In each
process the observed result must match it. Prepared searches
compare the exact list of IDs. The [separate differential
tests](../../examples/typesec/vault/) check histories, failed
policies, mixed authorities, changing clocks and concurrent edits.

- **Read** includes store access, checking authority, visibility,
  projection, lookup, release, audit and checking the observation.
  **Cold** adds a real update just before each read. It is a
  changed revision in a running process, with no attempt to flush
  hardware caches.
- **Prepared** starts with the projected representation for each
  selector. It excludes the vault, record matching, authority,
  projection, release and audit. Use it to explain a full read.
- **Write** updates an old row 1,024 times per observation,
  alternating its timestamp. It cannot enter the checked public
  prefix. Measure 64 such blocks per process. **Clock** runs an
  empty operation through the same timer.
- **Contention** has one writer and zero, one, three or seven
  independent single-domain readers. The writer requests a
  half-millisecond pause before each update or burst of 512.
  The writer checks its final record. Every reader must finish
  a nonempty sequence of checked requests. The harness uses the
  ordinary OCaml domain boundary for the older TypeSec callback
  types, restricted to these two stores and the fixed RBAC policy.
  Readers have their own vault and counters. The experiment does
  not establish safety for arbitrary user callbacks.

## What the columns mean

[Rotate the first variant](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/first/workloads.py) between pairs of rounds.
Reverse the order for the second round of a pair. Each cell gets
one new process per round. A timed read or write starts after
one warmup and a major collection. A pool is open before timing.
Fresh workers start inside the timed operation. The steady-state
counter uses monotonic time and process CPU time across domains.

The CSV key is phase, fixture, width, reader, domains and worker
mode. The exact number of operations per round is `runs`.
`minMs` and `medianMs` summarize elapsed time per operation over
rounds. `cpuMs` is the median CPU figure. For contention these
include the requested pauses, all reader work and joining.
`p50Us`, `p95Us` and `p99Us` use nearest ranks across all
individual observations. For contention these are **writer**
samples excluding pauses. `readP…` reports reader latencies, and
`readsPerSecond` the median aggregate rate over rounds.

`peakMiB` is the median process high-water mark. Retired
instructions, when available on macOS, also include setup and
teardown. Each ratio is the median of same-round quotients
against the named control. Less than one means the numerator
costs less. Ratios for contention include the paced interval.
Use writer tails alongside aggregate reader throughput.

`allocatedBytes` counts observed runtime allocations in a
separate process, using Memprof with a sampling rate of one.
It includes starting a pool and measures a single operation,
even when the timed trials reuse workers. Divide the write
profile by 1,024 for bytes per update. Variable-length
concurrent reads and the calibration have no allocation profile.
Blanks indicate unavailable measurements.
