# What does it cost to check two kinds of code together?

[The timers module](../../examples/timers/) contains both a
state machine on lists of jobs and parallel countdowns on
integer arrays. [One command checks the file](../../GUIDE.md#can-these-functions-share-a-file)
and its proof companion.

For these clocks, use the direct loop. It finished ahead
of two, four and eight domains in all twelve rounds for
each operation on both hosts. The proof and the caller
can share an object regardless of the execution choice.

## From source to a checked object

Measured [c6d8794f](https://github.com/querygraph/vox/commit/c6d8794ffcfb2ce09aaa160bec0e399abf9aed1f)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The full build includes two automatic data properties,
a law about closing a list of jobs, five machine claims
and twelve scheduler claims. The native runs exercise
the integer part of that same object.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | timers | prove | 9.950 / 10.062 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | timers | first build | 11.615 / 11.786 | 1.18 | 1.35 | 1.48 | 3.75 |
| Mac | timers | repeat, 1 worker | 1.937 / 2.020 | 0.20 | 0.17 | 0.51 | 1.50 |
| Mac | timers | repeat, 4 workers | 1.105 / 1.153 | 0.11 | 0.20 | 0.65 | 1.51 |
| Mac | timers | verify | 0.350 / 0.356 | 0.04 | 0.03 | 0.26 | 0.24 |
| Linux VM | timers | prove | 10.241 / 10.598 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | timers | first build | 12.708 / 13.069 | 1.24 | 1.28 | 1.08 | — |
| Linux VM | timers | repeat, 1 worker | 2.261 / 2.306 | 0.22 | 0.15 | 1.00 | — |
| Linux VM | timers | repeat, 4 workers | 1.476 / 1.568 | 0.15 | 0.16 | 1.00 | — |
| Linux VM | timers | verify | 0.341 / 0.361 | 0.03 | 0.02 | 0.30 | — |

A fresh proof of the whole module took a median 10.062 s on
the Mac and 10.598 s on Linux. With four workers, a repeated
build needed 1.153 and 1.568 s respectively. The offline
check took under 0.4 s at the median on both hosts. These
are costs for the combined module. We did not compare it
with splitting the same definitions across two files.

## Return the next time or check each change

[The client](timeouts.ml) prepares the signed input ahead
of the run. Every sixteen clocks include one at `min_int`,
one at `max_int`, one at zero, one at one and twelve ordinary
readings between −500 and 508.

- `timers` returns the time left on each clock. Compare with
  a reference that subtracts one in a wider type and clamps
  the result at zero.
- `valid` checks that each positive timer has decreased
  without going negative and that other timers return zero.
  Inspect every answer.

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
| Mac | timers | direct | 3.312 / 3.386 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | timers | 1 | 3.473 / 3.580 | 0.94× | 1.06 | 14.3 | 2.000 | 1.10 |
| Mac | timers | 2 | 12.975 / 13.869 | 0.24× | 6.01 | 60.1 | 8.001 | 5.83 |
| Mac | timers | 4 | 11.205 / 11.506 | 0.30× | 6.78 | 67.6 | 8.002 | 5.78 |
| Mac | timers | 8 | 10.494 / 10.711 | 0.32× | 7.95 | 69.9 | 8.004 | 5.92 |
| Mac | valid | direct | 3.197 / 3.297 | 1.00× | 1.00 | 10.2 | 2.000 | 1.00 |
| Mac | valid | 1 | 3.479 / 3.560 | 0.93× | 1.07 | 10.2 | 2.000 | 1.11 |
| Mac | valid | 2 | 13.517 / 13.894 | 0.24× | 6.13 | 56.5 | 8.001 | 6.18 |
| Mac | valid | 4 | 10.681 / 11.051 | 0.30× | 6.79 | 66.6 | 8.002 | 5.95 |
| Mac | valid | 8 | 9.897 / 10.304 | 0.32× | 8.01 | 68.9 | 8.004 | 6.10 |
| Linux VM | timers | direct | 3.201 / 3.397 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | timers | 1 | 3.395 / 3.634 | 0.95× | 1.06 | 16.4 | 2.000 | — |
| Linux VM | timers | 2 | 12.421 / 13.311 | 0.25× | 5.68 | 31.4 | 8.001 | — |
| Linux VM | timers | 4 | 18.262 / 20.119 | 0.17× | 8.20 | 36.5 | 8.002 | — |
| Linux VM | timers | 8 | 21.668 / 23.323 | 0.14× | 9.30 | 37.6 | 8.004 | — |
| Linux VM | valid | direct | 3.375 / 3.542 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | valid | 1 | 3.538 / 3.691 | 0.96× | 1.04 | 12.4 | 2.000 | — |
| Linux VM | valid | 2 | 13.002 / 14.211 | 0.25× | 5.48 | 28.4 | 8.001 | — |
| Linux VM | valid | 4 | 17.219 / 19.364 | 0.19× | 7.66 | 30.0 | 8.002 | — |
| Linux VM | valid | 8 | 22.462 / 23.880 | 0.15× | 9.36 | 34.0 | 8.004 | — |

Look at the allocation difference first. The direct loop
allocates a 2 MiB result. With several domains, the
[scheduler](../../lib/parallel.ml) also needs an array of
slots and stores an `Ok` or an `Error` at every position.
On these 64-bit systems one slot and one successful result
take 24 bytes together. That accounts for 6 MiB per batch
before worker setup. A final pass publishes the results in
index order.

A single subtraction leaves little work to offset these
costs. At eight domains, the Mac used 5.92 times the direct
instruction count for `timers` and 6.10 times for `valid`.
The slot array, ordered pass, coordination, allocation and
worker lifetime all contribute. This experiment does not
separate them. Even the slowest direct run beat the fastest
run with several domains in each comparison.

## Reproduce

Read the individual observations.

- build-timers · [Mac](data/build-timers-mac.json) · [Linux](data/build-timers-linux.json)
- timers · [Mac](data/timers-mac.json) · [Linux](data/timers-linux.json)
- valid · [Mac](data/valid-mac.json) · [Linux](data/valid-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build timers --run timers valid
```

For fresh measurements, start at the root of the measured
commit, `c6d8794f`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-timers.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-timers-$host.json" --program timers --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/timers-$host.json" --program timers \
  --pair valid "$out/valid-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
