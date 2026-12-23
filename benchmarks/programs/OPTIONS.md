# How expensive is a missing reading?

[The optional readings program](../../examples/optional/readings.ml)
increments each present value if the result fits. A gap and a
value at the upper limit both produce `None`. A second operation
checks each answer. [Write the proof](../../GUIDE.md#which-reading-did-we-get)
for the arithmetic, the array read and the surrounding traversal.

The direct loop won every paired comparison against two,
four or eight domains on both hosts. Returning a new optional
value and checking a Boolean cost different amounts. Both
operations were too short to benefit from these fresh workers.

## From source to a checked object

Measured [e0a34dcd](https://github.com/querygraph/vox/commit/e0a34dcd3413c2faf1499f464a9fb4abcca0d717)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The `bump` build covers the whole module. The sixteen claims
include three parallel calls and a check of the Boolean result
of every worker in `correct`. One of those calls, `require`,
reports the first missing or overflowing element. Both timed
calls complete without raising an error.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | bump | prove | 8.756 / 9.373 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | bump | first build | 10.515 / 11.207 | 1.18 | 1.35 | 1.46 | 3.80 |
| Mac | bump | repeat, 1 worker | 1.938 / 2.005 | 0.21 | 0.18 | 0.52 | 1.52 |
| Mac | bump | repeat, 4 workers | 1.025 / 1.109 | 0.11 | 0.20 | 0.70 | 1.53 |
| Mac | bump | verify | 0.325 / 0.352 | 0.04 | 0.04 | 0.27 | 0.23 |
| Linux VM | bump | prove | 9.564 / 12.038 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | bump | first build | 11.802 / 15.301 | 1.25 | 1.30 | 1.07 | — |
| Linux VM | bump | repeat, 1 worker | 2.310 / 2.389 | 0.21 | 0.15 | 1.00 | — |
| Linux VM | bump | repeat, 4 workers | 1.378 / 1.942 | 0.15 | 0.16 | 1.00 | — |
| Linux VM | bump | verify | 0.329 / 0.379 | 0.03 | 0.02 | 0.29 | — |

A repeated four-job build used a median 11% of the paired
fresh-proof time on the Mac and 15% in Linux. The first build
cost more than a fresh proof on both systems. Use the build
cache for repeated work. Use offline verification to check a
result you already have.

## Return values or check them

[The client](optional.ml) prepares the input before timing.
Of every sixteen readings, three are absent, one is `max_int`,
one is `min_int` and the other eleven are between −500 and 508.

- `bump` returns the new optional values. Compare them to
  a reference computed in 64-bit arithmetic before the run.
- `correct` calls the same function and checks its result.
  Verify that all 262,144 Boolean answers are true.

Each batch works on 262,144 inputs. The direct loop uses
`Iarray.init` and the same ordinary worker operation.
The parallel calls in the checked module request eight domains
and a grain of 256. The harness varies the available capacity
from one to eight, including worker startup and teardown in
every batch. Vox verifies the workers and their relationship
to the scheduler. The benchmarking client and the runtime
assumptions in the [Guide](../../GUIDE.md#put-the-parallel-call-in-your-module)
remain outside that proof.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | bump | direct | 14.436 / 15.570 | 1.00× | 1.00 | 33.1 | 5.000 | 1.00 |
| Mac | bump | 1 | 14.521 / 16.102 | 0.98× | 1.02 | 29.0 | 5.000 | 1.03 |
| Mac | bump | 2 | 25.711 / 27.936 | 0.56× | 2.40 | 89.6 | 11.001 | 1.97 |
| Mac | bump | 4 | 24.007 / 25.747 | 0.61× | 2.65 | 90.7 | 11.002 | 1.99 |
| Mac | bump | 8 | 22.734 / 24.255 | 0.64× | 3.08 | 99.3 | 11.004 | 2.02 |
| Mac | correct | direct | 3.895 / 4.233 | 1.00× | 1.00 | 18.0 | 2.000 | 1.00 |
| Mac | correct | 1 | 4.174 / 4.450 | 0.94× | 1.07 | 18.0 | 2.000 | 1.08 |
| Mac | correct | 2 | 16.113 / 17.886 | 0.24× | 5.80 | 68.5 | 8.001 | 4.54 |
| Mac | correct | 4 | 14.407 / 15.313 | 0.28× | 6.57 | 72.3 | 8.002 | 4.66 |
| Mac | correct | 8 | 13.778 / 14.689 | 0.29× | 7.59 | 77.5 | 8.004 | 4.77 |
| Linux VM | bump | direct | 12.454 / 13.448 | 1.00× | 1.00 | 29.2 | 5.000 | — |
| Linux VM | bump | 1 | 12.872 / 13.634 | 0.98× | 1.02 | 29.1 | 5.000 | — |
| Linux VM | bump | 2 | 33.497 / 36.493 | 0.36× | 2.64 | 48.5 | 11.001 | — |
| Linux VM | bump | 4 | 40.760 / 45.646 | 0.30× | 3.03 | 55.8 | 11.002 | — |
| Linux VM | bump | 8 | 48.727 / 57.001 | 0.24× | 3.56 | 61.2 | 11.004 | — |
| Linux VM | correct | direct | 3.818 / 4.062 | 1.00× | 1.00 | 20.1 | 2.000 | — |
| Linux VM | correct | 1 | 4.258 / 4.453 | 0.89× | 1.13 | 20.1 | 2.000 | — |
| Linux VM | correct | 2 | 22.051 / 23.281 | 0.17× | 5.58 | 33.1 | 8.001 | — |
| Linux VM | correct | 4 | 27.268 / 29.734 | 0.14× | 6.56 | 34.8 | 8.002 | — |
| Linux VM | correct | 8 | 33.116 / 38.821 | 0.11× | 8.62 | 40.1 | 8.004 | — |

The direct loop allocated 5 MiB to return the answers
and 2 MiB to check them. With two or more domains the extra
allocation was about 6 MiB in both cases. At eight domains
the Mac counted 2.02 times as many instructions for `bump`
and 4.77 times as many for `correct` as their direct runs.
The native objects produced by
Vox matched a separate direct compilation byte for byte.

The Mac's eight-domain median for `bump` improved on its
two-domain time. In the guest the median increased with each
additional doubling. Even the fastest multi-domain round was
slower than the slowest direct round for the same work on
that system. The observations include worker management,
synchronization, building the result and checking it.
They do not isolate the cost of worker startup. The next
useful comparison keeps the workers alive across batches.

## Reproduce

Read the individual observations.

- build-bump · [Mac](data/build-bump-mac.json) · [Linux](data/build-bump-linux.json)
- bump · [Mac](data/bump-mac.json) · [Linux](data/bump-linux.json)
- correct · [Mac](data/correct-mac.json) · [Linux](data/correct-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build bump --run bump correct
```

For fresh measurements, start at the root of the measured
commit, `e0a34dcd`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-bump.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-bump-$host.json" --program bump --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/bump-$host.json" --program bump \
  --pair correct "$out/correct-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
