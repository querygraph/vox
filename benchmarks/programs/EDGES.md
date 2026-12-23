# Does splitting the loop help?

Each true bit in [a signal](../../examples/edges/) marks
a reading higher than its predecessor. The first reading
has no predecessor and gets false. What happens when a
worker handles only part of this signal?

Keep the direct loop for these readings. Every run with
two, four or eight domains took longer than its reference
on both systems. A pool helped at two domains, but its
workers still had too little to do per reading.

## Prove the replacement first

Measured [a393dfd9](https://github.com/querygraph/vox/commit/a393dfd92a310d2529e1eaf28a4c0cafbdd50b2b)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The four program claims cover the [map, serial fill and
two parallel fills](../../examples/edges/edges.ml).
Thirty more cover their scheduler. The placement of a
boundary has no effect on any flag. [Try a lost rise](../../GUIDE.md#can-i-split-a-loop-without-changing-the-answer)
before comparing times.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | rising | prove | 8.096 / 8.209 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | rising | first build | 9.419 / 9.517 | 1.16 | 1.54 | 1.00 | 3.52 |
| Mac | rising | repeat, 1 worker | 1.579 / 1.605 | 0.20 | 0.31 | 0.31 | 1.40 |
| Mac | rising | repeat, 4 workers | 0.883 / 0.898 | 0.11 | 0.32 | 0.31 | 1.40 |
| Mac | rising | verify | 0.310 / 0.313 | 0.04 | 0.07 | 0.19 | 0.26 |
| Linux VM | rising | prove | 8.159 / 8.225 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | rising | first build | 9.353 / 9.460 | 1.15 | 1.33 | 1.00 | — |
| Linux VM | rising | repeat, 1 worker | 1.554 / 1.571 | 0.19 | 0.18 | 0.68 | — |
| Linux VM | rising | repeat, 4 workers | 0.858 / 0.868 | 0.11 | 0.19 | 0.68 | — |
| Linux VM | rising | verify | 0.300 / 0.304 | 0.04 | 0.04 | 0.17 | — |

Both kernels checked all 34 claims in a median of
8.209 seconds on the Mac and 8.225 in the guest.
Repeating the build with four workers took 0.898
and 0.868 seconds, about 56% of the time with one
worker. The Mac retired roughly the same number of
instructions with either setting. Checking the local
record offline took just over 0.3 seconds.

## Time the two replacements

[The driver](edges_scan.ml) prepares 262,144 signed readings.
It computes a separate answer with `Int.compare`. Every
timed batch checks every output against that answer.

- In `rising` the direct program is an immutable map. The
  replacement starts fresh domains and writes to a private
  array before copying its final contents.
- In `edges` the direct program already fills a private array.
  Its replacement keeps the copy and reuses a worker pool.
  The caller supplies the settings.

Both parallel versions request eight domains and use
ranges of 256 readings. There are 1,024 ranges with one
unit reply apiece. At capacity one the coordinator
executes the ranges. Each speed compares a parallel run
with the direct implementation in the same group.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | rising | direct | 2.740 / 2.782 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | rising | 1 | 2.946 / 2.992 | 0.93× | 1.07 | 14.3 | 4.008 | 0.90 |
| Mac | rising | 2 | 3.457 / 3.695 | 0.76× | 1.55 | 35.8 | 4.017 | 0.96 |
| Mac | rising | 4 | 3.753 / 3.973 | 0.70× | 1.95 | 45.4 | 4.018 | 0.99 |
| Mac | rising | 8 | 4.294 / 4.460 | 0.63× | 2.74 | 50.1 | 4.020 | 1.07 |
| Mac | edges | direct | 2.860 / 2.921 | 1.00× | 1.00 | 14.3 | 4.000 | 1.00 |
| Mac | edges | 1 | 2.810 / 2.874 | 1.03× | 0.97 | 14.3 | 4.008 | 1.05 |
| Mac | edges | 2 | 3.147 / 3.292 | 0.90× | 1.30 | 34.9 | 4.017 | 1.06 |
| Mac | edges | 4 | 3.283 / 3.565 | 0.82× | 1.60 | 47.4 | 4.019 | 1.10 |
| Mac | edges | 8 | 3.573 / 3.836 | 0.77× | 2.16 | 52.2 | 4.022 | 1.15 |
| Linux VM | rising | direct | 2.848 / 2.886 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | rising | 1 | 2.925 / 2.989 | 0.97× | 1.03 | 18.2 | 4.008 | — |
| Linux VM | rising | 2 | 3.676 / 4.166 | 0.70× | 1.67 | 20.5 | 4.017 | — |
| Linux VM | rising | 4 | 4.392 / 4.803 | 0.61× | 2.47 | 19.1 | 4.018 | — |
| Linux VM | rising | 8 | 6.805 / 7.023 | 0.42× | 3.64 | 19.1 | 4.020 | — |
| Linux VM | edges | direct | 2.842 / 2.893 | 1.00× | 1.00 | 16.5 | 4.000 | — |
| Linux VM | edges | 1 | 3.045 / 3.121 | 0.93× | 1.08 | 18.3 | 4.008 | — |
| Linux VM | edges | 2 | 3.229 / 3.427 | 0.86× | 1.37 | 24.9 | 4.017 | — |
| Linux VM | edges | 4 | 4.272 / 4.410 | 0.65× | 2.30 | 26.8 | 4.019 | — |
| Linux VM | edges | 8 | 6.929 / 7.175 | 0.40× | 5.05 | 25.4 | 4.022 | — |

At two domains the pooled version finished ahead of
the fresh version in all twelve pairs on the Mac and
eleven in the guest. Fresh time divided by pooled time
had a paired median of 1.136 on the Mac and 1.250 in
the guest. The two also differ in how they receive
their arguments. At eight domains the Mac still favored
the pool. In the guest the two were within 1%.

The map allocated 2,097,200 bytes per batch. Even the
sequential fill allocated 4,194,320 bytes because it
copied out the completed array. The eight-domain pool
allocated 4,217,088. Relative to the sequential fill it
used 2.16 times as much CPU time on the Mac and 5.05
times as much in the guest. It retired 15% more
instructions on the Mac. This small comparison leaves
little work to offset the cost of handing out ranges.

## Reproduce

Read the individual observations.

- build-rising · [Mac](data/build-rising-mac.json) · [Linux](data/build-rising-linux.json)
- rising · [Mac](data/rising-mac.json) · [Linux](data/rising-linux.json)
- edges · [Mac](data/edges-mac.json) · [Linux](data/edges-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build rising --run rising edges
```

For fresh measurements, start at the root of the measured
commit, `a393dfd9`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-rising.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-rising-$host.json" --program rising --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/rising-$host.json" --program rising \
  --pair edges "$out/edges-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
