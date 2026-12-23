# Can a bounded counter admit two people at once?

[The gate](../../examples/turnstile/gate.ml) counts people
in a room. One version uses a loop and a private reference.
The other threads the count through an immutable fold. A
[short exercise](../../GUIDE.md#can-a-turnstile-count-one-person-twice)
shows why an upper bound alone can miss a double admission.

The private counter and the fold allocated exactly
the same amount at every capacity. The Mac ran them
at nearly the same speed. In the Linux guest the
fold beat the private counter in all twelve paired
rounds both directly and at four domains.

## Check the motion and the result

Measured [ce7ab510](https://github.com/querygraph/vox/commit/ce7ab510feec9fd86a52bd9d95dcb8e5357ddbaf)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Seven claims cover both versions and their helpers. A
private invariant bounds the running count. A public step
predicate specifies the change on **each** event. The
imperative version also checks the loop interval. Both
functions build without a parallel library. An independent
compilation with no proof tools reproduced the objects.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | turnloop | prove | 6.131 / 6.335 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | turnloop | first build | 7.699 / 7.810 | 1.24 | 1.39 | 1.32 | 3.52 |
| Mac | turnloop | repeat, 1 worker | 1.734 / 1.748 | 0.28 | 0.22 | 0.69 | 1.41 |
| Mac | turnloop | repeat, 4 workers | 1.022 / 1.029 | 0.16 | 0.24 | 0.71 | 1.41 |
| Mac | turnloop | verify | 0.442 / 0.450 | 0.07 | 0.06 | 0.41 | 0.35 |
| Linux VM | turnloop | prove | 6.267 / 6.536 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | turnloop | first build | 7.833 / 8.451 | 1.26 | 1.34 | 1.00 | — |
| Linux VM | turnloop | repeat, 1 worker | 1.862 / 1.903 | 0.29 | 0.18 | 0.71 | — |
| Linux VM | turnloop | repeat, 4 workers | 1.073 / 1.116 | 0.17 | 0.19 | 0.71 | — |
| Linux VM | turnloop | verify | 0.471 / 0.476 | 0.07 | 0.04 | 0.17 | — |

The proof took 6.131 s at best and 6.335 s at the
median on the Mac. In the guest the figures were
6.267 and 6.536 s. A repeat build with one worker
took 1.748 and 1.903 s at the median. Four workers
brought the time down to 1.029 and 1.116 s, using
slightly more CPU. Verification alone took 0.450
and 0.476 s.

## Count 1,048,576 events

[The driver](turnstile.ml) creates 1,024 independent rooms
of 1,024 events each. The rooms have space for 0, 2, 37
or `max_int` people and start full or empty. Before timing,
the driver adds or subtracts one in a wider integer and
clamps the result at each step.

- `turnloop` calls `Gate.count` with a private reference.
- `turnfold` calls `Gate.accumulate` with a left fold.

Every timed call checks the starting state and compares
the final result for every room with its prepared answer.
One room always sees events in order. The driver processes
rooms with `Iarray.init` in the direct version. The other
versions use the measured revision of Aurox at a grain
of eight rooms. One domain runs inline. Higher capacities
reuse a pool. The seven claims concern the functions on
one room. The driver owns the outer schedule.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | turnloop | direct | 1.384 / 1.419 | 1.00× | 1.00 | 10.9 | 0.008 | 1.00 |
| Mac | turnloop | 1 | 1.390 / 1.410 | 1.00× | 1.00 | 10.9 | 0.008 | 1.00 |
| Mac | turnloop | 2 | 0.748 / 0.758 | 1.86× | 1.06 | 11.4 | 0.017 | 1.05 |
| Mac | turnloop | 4 | 0.401 / 0.414 | 3.42× | 1.11 | 11.8 | 0.019 | 1.11 |
| Mac | turnloop | 8 | 0.243 / 0.256 | 5.63× | 1.22 | 12.4 | 0.022 | 1.22 |
| Mac | turnfold | direct | 1.420 / 1.432 | 1.00× | 1.00 | 10.9 | 0.008 | 1.00 |
| Mac | turnfold | 1 | 1.415 / 1.439 | 1.00× | 1.00 | 10.9 | 0.008 | 1.00 |
| Mac | turnfold | 2 | 0.766 / 0.780 | 1.85× | 1.06 | 11.4 | 0.017 | 1.06 |
| Mac | turnfold | 4 | 0.413 / 0.422 | 3.39× | 1.11 | 11.8 | 0.019 | 1.13 |
| Mac | turnfold | 8 | 0.251 / 0.260 | 5.59× | 1.24 | 12.4 | 0.022 | 1.25 |
| Linux VM | turnloop | direct | 2.006 / 2.028 | 1.00× | 1.00 | 12.6 | 0.008 | — |
| Linux VM | turnloop | 1 | 2.006 / 2.025 | 1.00× | 1.00 | 12.5 | 0.008 | — |
| Linux VM | turnloop | 2 | 1.122 / 1.139 | 1.78× | 1.07 | 13.0 | 0.017 | — |
| Linux VM | turnloop | 4 | 0.685 / 0.752 | 2.72× | 1.20 | 13.0 | 0.019 | — |
| Linux VM | turnloop | 8 | 0.763 / 0.874 | 2.32× | 1.63 | 13.2 | 0.022 | — |
| Linux VM | turnfold | direct | 1.825 / 1.844 | 1.00× | 1.00 | 12.6 | 0.008 | — |
| Linux VM | turnfold | 1 | 1.815 / 1.851 | 1.00× | 1.00 | 12.5 | 0.008 | — |
| Linux VM | turnfold | 2 | 1.013 / 1.063 | 1.76× | 1.08 | 13.0 | 0.017 | — |
| Linux VM | turnfold | 4 | 0.658 / 0.696 | 2.66× | 1.20 | 12.9 | 0.019 | — |
| Linux VM | turnfold | 8 | 0.742 / 0.835 | 2.22× | 1.65 | 13.1 | 0.022 | — |

On the Mac the loop ran in 1.419 ms at the median
directly and 0.256 ms at eight domains. The fold
took 1.432 and 0.260 ms. The best eight-domain times
were 0.243 and 0.251 ms. Both beat the direct
driver in all twelve rounds, with paired speedups
of 5.63× and 5.59×. The loop used 1.22 times the
CPU time and instructions. The ratios for the fold
were 1.24 and 1.25.

In the guest the best medians were at four domains.
The loop took 0.685 ms at best and 0.752 ms at the
median. The fold took 0.658 and 0.696 ms. The paired
median ratio of loop time to fold time was 1.064.
Both used 1.20 times the direct CPU time. Using eight
domains increased elapsed and CPU time for both.

Each implementation allocated 8,200 bytes directly,
19,568 at four domains and 22,608 at eight. The
private reference added no measurable allocation.
At eight domains peak memory rose from 10.9 MiB to
12.4 MiB on the Mac and from 12.6 MiB to 13.2 MiB
for the loop and 13.1 MiB for the fold on Linux.

## Reproduce

Read the individual observations.

- build-turnloop · [Mac](data/build-turnloop-mac.json) · [Linux](data/build-turnloop-linux.json)
- turnloop · [Mac](data/turnloop-mac.json) · [Linux](data/turnloop-linux.json)
- turnfold · [Mac](data/turnfold-mac.json) · [Linux](data/turnfold-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build turnloop --run turnloop turnfold
```

For fresh measurements, start at the root of the measured
commit, `ce7ab510`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-turnloop.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-turnloop-$host.json" --program turnloop --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/turnloop-$host.json" --program turnloop \
  --pair turnfold "$out/turnfold-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
