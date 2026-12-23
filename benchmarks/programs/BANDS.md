# A range for the whole batch

[Each counter](../../examples/bands/band.ml) may advance by
one when a shared band is active. Vox uses a machine bound
on the upper endpoint. Follow the [contract and law](../../GUIDE.md#where-must-an-increment-stop)
for the two promises that survive a change of schedule.

Both jobs allocated the same number of bytes at every
capacity. The counters cost no more space than the Boolean
answers. Switching from one domain to two had a much
larger effect than changing the result type.

## From source to a checked object

Measured [66c167eb](https://github.com/querygraph/vox/commit/66c167ebeaeff1145c8cc839c2b493bb79bcbaba)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Seven claims about the application and 24 scheduler claims
are checked. The result contract permits a step precisely
inside the active band. A separate law states what happens
with the switch off.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | bands | prove | 8.601 / 9.099 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | bands | first build | 10.152 / 10.499 | 1.18 | 1.34 | 1.41 | 3.71 |
| Mac | bands | repeat, 1 worker | 1.834 / 1.932 | 0.21 | 0.18 | 0.58 | 1.48 |
| Mac | bands | repeat, 4 workers | 1.050 / 1.104 | 0.12 | 0.20 | 0.62 | 1.49 |
| Mac | bands | verify | 0.349 / 0.369 | 0.04 | 0.04 | 0.26 | 0.26 |
| Linux VM | bands | prove | 10.412 / 11.030 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | bands | first build | 12.679 / 13.625 | 1.21 | 1.26 | 1.08 | — |
| Linux VM | bands | repeat, 1 worker | 2.307 / 2.414 | 0.23 | 0.15 | 1.00 | — |
| Linux VM | bands | repeat, 4 workers | 1.473 / 1.614 | 0.15 | 0.17 | 1.00 | — |
| Linux VM | bands | verify | 0.377 / 0.412 | 0.04 | 0.02 | 0.31 | — |

The proof for this source covers any band that the caller
can supply. Fresh proof medians were 9.099 s on the Mac
and 11.030 s in the guest. Rebuilding with four workers
took 1.104 s and 1.614 s. Checking the evidence offline
took 0.369 s and 0.412 s. Changing the band at run time
requires no build.

## Share one band across 262,144 counters

[The benchmark](bands.ml) runs on values between −32,768
and 32,767. Exactly three eighths fall inside the active
band. `bands` writes the next values and checks them in
order. `exact` writes one Boolean per counter and checks
every result. Both request eight domains with a grain of
256. Timing includes the final scan.

The direct version runs `Iarray.init` on the same element
operation. The pooled version calls the two checked exports.
We warm the pool before timing. For allocation we include
its full lifetime and one batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | bands | direct | 3.507 / 3.932 | 1.00× | 1.00 | 10.3 | 2.000 | 1.00 |
| Mac | bands | 1 | 3.316 / 3.819 | 1.03× | 0.97 | 10.3 | 2.001 | 0.97 |
| Mac | bands | 2 | 13.314 / 15.209 | 0.26× | 5.46 | 72.8 | 8.002 | 4.74 |
| Mac | bands | 4 | 9.031 / 9.810 | 0.40× | 5.01 | 78.3 | 8.003 | 4.25 |
| Mac | bands | 8 | 8.068 / 8.617 | 0.46× | 5.78 | 77.8 | 8.006 | 4.35 |
| Mac | exact | direct | 3.855 / 3.993 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | exact | 1 | 3.459 / 3.982 | 1.00× | 1.00 | 12.4 | 2.001 | 0.97 |
| Mac | exact | 2 | 12.007 / 14.562 | 0.28× | 5.11 | 70.8 | 8.002 | 4.49 |
| Mac | exact | 4 | 8.839 / 9.736 | 0.42× | 4.88 | 79.4 | 8.003 | 4.11 |
| Mac | exact | 8 | 7.841 / 8.482 | 0.47× | 5.67 | 77.3 | 8.006 | 4.24 |
| Linux VM | bands | direct | 3.332 / 3.578 | 1.00× | 1.00 | 12.5 | 2.000 | — |
| Linux VM | bands | 1 | 3.413 / 3.646 | 0.97× | 1.04 | 12.5 | 2.001 | — |
| Linux VM | bands | 2 | 12.359 / 12.824 | 0.27× | 5.19 | 36.4 | 8.002 | — |
| Linux VM | bands | 4 | 9.096 / 9.917 | 0.35× | 5.66 | 45.3 | 8.003 | — |
| Linux VM | bands | 8 | 12.278 / 14.660 | 0.24× | 9.20 | 57.7 | 8.006 | — |
| Linux VM | exact | direct | 3.346 / 3.760 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | exact | 1 | 3.401 / 3.546 | 1.05× | 0.95 | 12.5 | 2.001 | — |
| Linux VM | exact | 2 | 12.179 / 12.563 | 0.29× | 4.83 | 36.5 | 8.002 | — |
| Linux VM | exact | 4 | 9.009 / 10.548 | 0.39× | 5.21 | 46.3 | 8.003 | — |
| Linux VM | exact | 8 | 11.728 / 14.124 | 0.27× | 8.53 | 56.5 | 8.006 | — |

A counter and a Boolean each fit in one word. The 262,144
result words take 2 MiB either way, nearly the entire
allocation in a direct run. Both jobs share a single band.
At two domains, the scheduler also needs room to collect
the results in order. The allocation rose by about 6 MiB.

The direct counter job won ten of twelve pairs against the
direct audit on each system. The median ratio of the times
was 0.988 on the Mac and 0.947 in the guest. Each job
checks its output differently, so this comparison includes
the cost of two different scans.

At eight domains the counter job used 5.78 times as much CPU
time as direct execution on the Mac and 9.20 times as much
in the guest. The Mac retired 4.35 times as many instructions.
Neither workload beat its own direct time in any round with
two or more domains.

## Reproduce

Read the individual observations.

- build-bands · [Mac](data/build-bands-mac.json) · [Linux](data/build-bands-linux.json)
- bands · [Mac](data/bands-mac.json) · [Linux](data/bands-linux.json)
- exact · [Mac](data/exact-mac.json) · [Linux](data/exact-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build bands --run bands exact
```

For fresh measurements, start at the root of the measured
commit, `66c167eb`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-bands.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-bands-$host.json" --program bands --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/bands-$host.json" --program bands \
  --pair exact "$out/exact-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
