# How much does a checked call across files cost?

A [dispatch worker](../../examples/dispatch/dispatch.ml) reads an item
count through [a shelf interface](../../examples/dispatch/shelf.mli).
Only positive counts allow a shipment. The caller must justify
both library calls. [Trace one reservation](../../GUIDE.md#what-if-another-team-owns-the-library).

Keep the direct loop for these two small operations. It won
each of the 144 paired comparisons with two, four or eight
domains, across both return types and both hosts. The useful
speedup here came during development. Rechecking an unchanged
pair with four proof workers took less than a sixth of the
time of a fresh proof on either host.

## From source to a checked object

Measured [575d71e7](https://github.com/querygraph/vox/commit/575d71e7d81db32263cf8cdd407e4bdf9c57c7b1)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The build verifies the selected shelf implementation, its
companion proof and the dispatch module together. The 22 claims
include safety of the provider, the required index proof,
the stock precondition at the call site and the scheduler
claims. This timing includes the work of both compilation units.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | reserve | prove | 8.107 / 8.645 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | reserve | first build | 9.580 / 9.780 | 1.15 | 1.33 | 1.32 | 3.22 |
| Mac | reserve | repeat, 1 worker | 1.679 / 1.736 | 0.20 | 0.17 | 0.47 | 1.20 |
| Mac | reserve | repeat, 4 workers | 0.922 / 0.958 | 0.11 | 0.19 | 0.59 | 1.21 |
| Mac | reserve | verify | 0.309 / 0.325 | 0.04 | 0.04 | 0.27 | 0.21 |
| Linux VM | reserve | prove | 7.953 / 8.581 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | reserve | first build | 10.042 / 10.885 | 1.26 | 1.34 | 1.07 | — |
| Linux VM | reserve | repeat, 1 worker | 1.855 / 1.997 | 0.23 | 0.14 | 1.00 | — |
| Linux VM | reserve | repeat, 4 workers | 1.252 / 1.363 | 0.16 | 0.18 | 1.00 | — |
| Linux VM | reserve | verify | 0.281 / 0.311 | 0.04 | 0.02 | 0.32 | — |

Four workers cut the median wait for a repeated build from
1.736 to 0.958 seconds on the Mac and from 1.997 to 1.363
seconds in Linux. On the Mac this still required more
instructions than a fresh proof. The work includes auditing
the stored evidence. Use `verify` for an offline check of a
particular result.

## Reserve stock or check the answer

[The client](reserve.ml) prepares each group of sixteen input
counts with three zeros, both signed limits and eleven ordinary
positive values.

- `reserve` publishes the remaining stock, or `None` if no
  reservation is possible. Check the array against an independent
  result computed before the run.
- `stock` validates the reservation in the worker. Check every
  Boolean at the end.

Both variants use the same provider. The direct baseline also
calls through its interface, so the timing cannot isolate the
cost of an extra compilation unit.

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
| Mac | reserve | direct | 11.441 / 11.617 | 1.00× | 1.00 | 24.2 | 5.000 | 1.00 |
| Mac | reserve | 1 | 11.995 / 12.270 | 0.95× | 1.05 | 24.3 | 5.000 | 1.03 |
| Mac | reserve | 2 | 20.440 / 21.156 | 0.55× | 2.47 | 68.5 | 11.001 | 2.07 |
| Mac | reserve | 4 | 17.976 / 18.294 | 0.63× | 2.61 | 64.9 | 11.002 | 2.04 |
| Mac | reserve | 8 | 17.257 / 17.576 | 0.67× | 3.10 | 75.2 | 11.004 | 2.08 |
| Mac | stock | direct | 2.466 / 2.570 | 1.00× | 1.00 | 10.2 | 2.000 | 1.00 |
| Mac | stock | 1 | 2.508 / 2.583 | 0.99× | 1.01 | 10.2 | 2.000 | 1.10 |
| Mac | stock | 2 | 11.204 / 11.602 | 0.22× | 6.57 | 45.4 | 8.001 | 6.07 |
| Mac | stock | 4 | 8.881 / 9.169 | 0.28× | 7.29 | 55.4 | 8.002 | 5.85 |
| Mac | stock | 8 | 8.517 / 8.682 | 0.29× | 8.96 | 60.7 | 8.004 | 6.01 |
| Linux VM | reserve | direct | 10.135 / 10.932 | 1.00× | 1.00 | 26.2 | 5.000 | — |
| Linux VM | reserve | 1 | 10.312 / 11.546 | 0.97× | 1.03 | 26.2 | 5.000 | — |
| Linux VM | reserve | 2 | 21.320 / 22.787 | 0.48× | 2.82 | 47.2 | 11.001 | — |
| Linux VM | reserve | 4 | 20.023 / 22.272 | 0.51× | 3.30 | 37.5 | 11.002 | — |
| Linux VM | reserve | 8 | 20.502 / 22.850 | 0.49× | 4.38 | 43.0 | 11.004 | — |
| Linux VM | stock | direct | 2.359 / 2.508 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | stock | 1 | 2.581 / 2.751 | 0.90× | 1.10 | 12.4 | 2.000 | — |
| Linux VM | stock | 2 | 11.766 / 12.855 | 0.20× | 7.01 | 27.4 | 8.001 | — |
| Linux VM | stock | 4 | 9.836 / 10.855 | 0.23× | 8.91 | 25.3 | 8.002 | — |
| Linux VM | stock | 8 | 12.162 / 13.127 | 0.19× | 12.75 | 29.4 | 8.004 | — |

The direct path allocates 5,242,888 bytes per reservation batch
on both hosts, and 2,097,160 for the Boolean batch. At eight domains
the reservation batch allocates 11,538,624 bytes
and the Boolean one allocates 8,392,896 bytes. Both workers
run across a temporary array of success or exception slots before
a final ordered read constructs the result. Domains are created
for each batch. The measurements include all that work, and
cannot apportion the difference between startup, allocation,
collection and the cost of coordination.

The proof has no runtime call here. The installed tests compared
the native objects from Vox with direct compilation on both hosts.

## Reproduce

Read the individual observations.

- build-reserve · [Mac](data/build-reserve-mac.json) · [Linux](data/build-reserve-linux.json)
- reserve · [Mac](data/reserve-mac.json) · [Linux](data/reserve-linux.json)
- stock · [Mac](data/stock-mac.json) · [Linux](data/stock-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build reserve --run reserve stock
```

For fresh measurements, start at the root of the measured
commit, `575d71e7`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-reserve.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-reserve-$host.json" --program reserve --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/reserve-$host.json" --program reserve \
  --pair stock "$out/stock-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
