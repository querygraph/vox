# What does a plan cost in parallel?

[One communication plan](../../examples/duals/) suffices
to state compatibility. The [proof of a batch](../../GUIDE.md#can-one-proof-cover-a-whole-batch)
ties every partner and every check to the input at the same
position. Here both complete parallel calls are in the checked
OxCaml file.

Every parallel configuration above one domain beat the
direct loop in all twelve rounds for both operations.
Eight domains gave the shortest median on the Mac. Four
did in the guest. Returning a single bit of information
about each plan also reduced the peak memory footprint.

## From source to a checked object

Measured [da8eadaf](https://github.com/querygraph/vox/commit/da8eadafaa1345c6f14d359b89d178ffa13730af)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The module gets four client proofs and 24 scheduler proofs.
Three client proofs are automatic. The companion supplies
the round-trip law. The optional hand proof of compatibility
is a separate installed test.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | partners | prove | 9.205 / 9.775 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | partners | first build | 11.410 / 11.603 | 1.18 | 1.35 | 1.42 | 3.74 |
| Mac | partners | repeat, 1 worker | 1.951 / 2.012 | 0.20 | 0.18 | 0.49 | 1.49 |
| Mac | partners | repeat, 4 workers | 1.088 / 1.140 | 0.11 | 0.20 | 0.63 | 1.51 |
| Mac | partners | verify | 0.346 / 0.368 | 0.04 | 0.04 | 0.26 | 0.24 |
| Linux VM | partners | prove | 9.053 / 9.188 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | partners | first build | 11.197 / 11.497 | 1.24 | 1.32 | 1.08 | — |
| Linux VM | partners | repeat, 1 worker | 2.173 / 2.215 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | partners | repeat, 4 workers | 1.415 / 1.433 | 0.15 | 0.18 | 1.00 | — |
| Linux VM | partners | verify | 0.324 / 0.333 | 0.04 | 0.02 | 0.29 | — |

A fresh proof including the scheduler took a median
9.775 s on the Mac and 9.188 s in the guest. With four
workers, an unchanged build needed 1.140 s and 1.433 s.
Offline checks needed 0.368 s and 0.333 s. The times
include both operations and the handwritten law.

## Return the partner or check it in the worker

[The native driver](plans.ml) constructs 1,024 different plans,
each with 256 labelled leaves and 255 branches. Both operations
construct a partner and check its shape against the input.
`partners` returns every plan. A sequential pass by the caller
checks them all. `validate` checks compatibility inside the
worker. Only the Boolean array reaches the caller, which checks
that every entry is true. Both final checks are inside the
timer. The two interfaces serve different callers.

Both entry points request eight domains with a grain of 16.
The direct case uses the same element operation with
`Iarray.init`. Pool creation and shutdown are outside the
steady-state timer. The allocation profile includes one
cold batch and the lifetime of the pool. The checked proof
covers the two calls. The driver remains ordinary OxCaml.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | partners | direct | 33.539 / 34.669 | 1.00× | 1.00 | 48.6 | 9.984 | 1.00 |
| Mac | partners | 1 | 33.542 / 34.534 | 1.00× | 1.00 | 48.6 | 9.985 | 1.00 |
| Mac | partners | 2 | 20.146 / 21.725 | 1.61× | 0.93 | 108.1 | 10.009 | 0.82 |
| Mac | partners | 4 | 12.959 / 14.898 | 2.31× | 1.00 | 175.5 | 10.011 | 0.80 |
| Mac | partners | 8 | 10.643 / 11.197 | 3.04× | 1.17 | 199.3 | 10.014 | 0.99 |
| Mac | validate | direct | 4.167 / 4.456 | 1.00× | 1.00 | 24.5 | 9.984 | 1.00 |
| Mac | validate | 1 | 4.266 / 4.527 | 0.98× | 1.03 | 24.5 | 9.985 | 1.00 |
| Mac | validate | 2 | 2.067 / 2.306 | 1.89× | 1.04 | 33.3 | 10.009 | 1.04 |
| Mac | validate | 4 | 1.252 / 1.332 | 3.28× | 1.15 | 47.6 | 10.011 | 1.38 |
| Mac | validate | 8 | 0.893 / 0.935 | 4.73× | 1.46 | 67.7 | 10.014 | 2.25 |
| Linux VM | partners | direct | 44.085 / 46.307 | 1.00× | 1.00 | 50.6 | 9.984 | — |
| Linux VM | partners | 1 | 44.124 / 46.232 | 1.00× | 1.00 | 50.6 | 9.985 | — |
| Linux VM | partners | 2 | 28.215 / 30.532 | 1.51× | 1.00 | 106.1 | 10.009 | — |
| Linux VM | partners | 4 | 21.596 / 23.287 | 2.00× | 1.02 | 180.1 | 10.011 | — |
| Linux VM | partners | 8 | 22.213 / 24.224 | 1.90× | 1.08 | 191.4 | 10.014 | — |
| Linux VM | validate | direct | 16.932 / 17.489 | 1.00× | 1.00 | 26.6 | 9.984 | — |
| Linux VM | validate | 1 | 17.413 / 17.900 | 0.98× | 1.03 | 26.6 | 9.985 | — |
| Linux VM | validate | 2 | 9.012 / 9.740 | 1.80× | 1.09 | 35.1 | 10.009 | — |
| Linux VM | validate | 4 | 5.022 / 5.253 | 3.29× | 1.14 | 51.2 | 10.011 | — |
| Linux VM | validate | 8 | 5.280 / 5.868 | 2.96× | 1.23 | 69.4 | 10.014 | — |

Both operations allocated exactly the same number of
bytes at every capacity. Each constructs all 1,024 trees.
Only the caller of `partners` needs them to remain live
for a full batch. At eight domains on the Mac the peak
was 199.3 MiB for `partners` and 67.7 MiB for `validate`.
At four in the guest the figures were 180.1 and 51.2 MiB.

On the Mac the paired speedups at eight domains were
3.04× for returning complete partners and 4.73× for
checking them in the workers. The second used 1.46 times
the CPU and 2.25 times the instructions of its own direct
loop. In the guest the paired speedups at four were 2.00×
and 3.29×. Going to eight increased the median elapsed
time and peak memory for both operations there.

Choose the interface first. If a later step uses the
partners, the Boolean result leaves that step undone.
If the caller needs only the compatibility test, the
workers can finish it before returning and the caller
can skip the traversal of all the plans.

## Reproduce

Read the individual observations.

- build-partners · [Mac](data/build-partners-mac.json) · [Linux](data/build-partners-linux.json)
- partners · [Mac](data/partners-mac.json) · [Linux](data/partners-linux.json)
- validate · [Mac](data/validate-mac.json) · [Linux](data/validate-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build partners --run partners validate
```

For fresh measurements, start at the root of the measured
commit, `da8eadaf`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-partners.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-partners-$host.json" --program partners --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/partners-$host.json" --program partners \
  --pair validate "$out/validate-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
