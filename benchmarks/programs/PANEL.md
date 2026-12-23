# What does a promise about every result cost?

[Panel](../../examples/panel/panel.ml) treats the value at every
position as a counter. It advances unless already at the largest
machine integer. [The exercise](../../GUIDE.md#what-did-each-worker-return)
shows how a safe read can still return the wrong result.

At four and eight domains a reused pool beat a fresh group
in all 48 pairs over both machines. The direct loop beat
both in every one of those rounds. Incrementing one integer
is a small job to give a worker.

## From source to a checked object

Measured [cd42d1f6](https://github.com/querygraph/vox/commit/cd42d1f60183ddca980b97dc0fed2b102ff6283f)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Four claims cover the predicate, the operation, the batch and
the call through a pool. Another 24 cover scheduling. The
signature attaches both workers to the same `correct` function.
The proof term is generated.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | press | prove | 10.278 / 10.342 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | press | first build | 11.635 / 11.788 | 1.14 | 1.28 | 1.39 | 3.58 |
| Mac | press | repeat, 1 worker | 1.905 / 2.028 | 0.20 | 0.17 | 0.70 | 1.45 |
| Mac | press | repeat, 4 workers | 1.035 / 1.067 | 0.10 | 0.18 | 0.73 | 1.45 |
| Mac | press | verify | 0.370 / 0.377 | 0.04 | 0.04 | 0.39 | 0.26 |
| Linux VM | press | prove | 11.040 / 11.363 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | press | first build | 12.684 / 13.409 | 1.17 | 1.22 | 1.00 | — |
| Linux VM | press | repeat, 1 worker | 1.996 / 2.027 | 0.18 | 0.13 | 1.00 | — |
| Linux VM | press | repeat, 4 workers | 1.252 / 1.378 | 0.12 | 0.13 | 1.00 | — |
| Linux VM | press | verify | 0.343 / 0.349 | 0.03 | 0.02 | 0.23 | — |

A fresh proof for the whole module took a median 10.342 s
on Mac and 11.363 s in the Linux guest. A repeated build
with four workers took 1.067 s and 1.378 s. Offline checks
took 0.377 s and 0.349 s. A fresh proof must also show
that the predicate itself can execute safely.
Both implementations have contracts, so the difference
between their native times measures scheduling. Neither
worker calls `correct` to check each result at run time.

## One batch of 262,144 counters

[The driver](panels.ml) puts the largest and the smallest
integer at residues zero and one modulo 127. Other values
are the position less 1,024. Each result is compared with an
array prepared before timing using a separate implementation.

- `press` starts and finishes a group of workers each time.
- `again` keeps one pool alive across batches.

Both ask for eight domains with grain 256. The direct comparison
calls `Panel.advance` inside `Iarray.init`. All versions check
the length and every entry. The elapsed time includes checking
the result. Allocation includes one lifetime and one batch.
Each speedup uses its own direct run. Compare the times of
`press` and `again` at the same capacity for the effect of
reusing workers.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | press | direct | 2.786 / 2.831 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | press | 1 | 3.015 / 3.085 | 0.92× | 1.09 | 14.2 | 2.000 | 1.13 |
| Mac | press | 2 | 12.750 / 13.234 | 0.21× | 6.68 | 60.6 | 8.001 | 5.87 |
| Mac | press | 4 | 10.752 / 11.106 | 0.26× | 7.72 | 67.5 | 8.002 | 5.80 |
| Mac | press | 8 | 10.219 / 10.473 | 0.27× | 9.03 | 72.0 | 8.004 | 5.93 |
| Mac | again | direct | 2.747 / 2.830 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | again | 1 | 3.019 / 3.066 | 0.92× | 1.09 | 14.3 | 2.001 | 1.13 |
| Mac | again | 2 | 11.354 / 12.549 | 0.23× | 6.21 | 60.8 | 8.002 | 5.69 |
| Mac | again | 4 | 8.772 / 9.089 | 0.32× | 6.43 | 84.2 | 8.003 | 5.21 |
| Mac | again | 8 | 7.818 / 8.032 | 0.35× | 7.45 | 80.7 | 8.006 | 5.33 |
| Linux VM | press | direct | 2.617 / 2.765 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | press | 1 | 3.102 / 3.198 | 0.86× | 1.18 | 16.4 | 2.000 | — |
| Linux VM | press | 2 | 18.882 / 20.238 | 0.14× | 7.13 | 30.6 | 8.001 | — |
| Linux VM | press | 4 | 21.362 / 26.067 | 0.11× | 9.00 | 33.4 | 8.002 | — |
| Linux VM | press | 8 | 31.620 / 34.838 | 0.08× | 11.57 | 38.1 | 8.004 | — |
| Linux VM | again | direct | 2.615 / 2.715 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | again | 1 | 3.138 / 3.244 | 0.84× | 1.18 | 16.4 | 2.001 | — |
| Linux VM | again | 2 | 16.357 / 18.351 | 0.16× | 6.86 | 38.4 | 8.002 | — |
| Linux VM | again | 4 | 16.659 / 19.417 | 0.14× | 9.18 | 51.3 | 8.003 | — |
| Linux VM | again | 8 | 19.935 / 23.995 | 0.11× | 12.03 | 64.2 | 8.006 | — |

The direct build and checked build gave identical native
objects. Both direct loops allocated 2,097,200 bytes. At
eight domains the pooled job allocated 8,394,832 bytes
including setup for one batch. As in the [meter](METER.md),
an intermediate array and a wrapper for each answer account
for 6 MiB. Retaining the workers leaves those costs in place.

At eight domains the median paired ratio of fresh to pooled
time was 1.311 on Mac and 1.378 in the guest. Reuse on the
Mac brought the median down from 10.473 to 8.032 ms, at
7.45 times the CPU time and 5.33 times the instructions of
the direct loop. At two domains the pooled job won ten of
twelve rounds against fresh workers on each machine.

The guest illustrates a tradeoff. At eight domains, reuse
brought median time down to 23.995 ms from 34.838 ms.
Peak memory rose from 38.1 to 64.2 MiB. CPU time relative
to the direct loop rose from 11.57 to 12.03. Direct execution
won all 144 pairs against multiple domains. We would use
it for this panel.

## Reproduce

Read the individual observations.

- build-press · [Mac](data/build-press-mac.json) · [Linux](data/build-press-linux.json)
- press · [Mac](data/press-mac.json) · [Linux](data/press-linux.json)
- again · [Mac](data/again-mac.json) · [Linux](data/again-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build press --run press again
```

For fresh measurements, start at the root of the measured
commit, `cd42d1f6`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-press.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-press-$host.json" --program press --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/press-$host.json" --program press \
  --pair again "$out/again-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
