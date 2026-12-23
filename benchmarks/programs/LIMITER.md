# Do all the samples agree?

[The limiter](../../examples/limiter/) accepts a pair of
limits and an immutable array of signed samples. A worker
keeps the signal in range. Another reports the original
value at every position where the signal changed.
[The Guide](../../GUIDE.md#can-i-use-my-old-loop-as-the-specification)
shows how to compare each worker to a direct loop.

The direct limiter was faster than every run with two
or more domains on both hosts. The audit behaved
differently. On the Mac it finished sooner with four
or eight domains in all twelve rounds. On Linux it
took longer in every round at those capacities.

## From source to a checked object

Measured [3d886eb9](https://github.com/querygraph/vox/commit/3d886eb98683fdc08396e4e75716b54dc976b780)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The module introduces two predicates and four operations.
The two parallel claims relate each returned value to the
actual computation of a corresponding direct traversal.
Six client claims and 24 scheduler claims cover the module.
All six proofs are automatic. Only two attributes name the
references.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | limit | prove | 7.893 / 7.940 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | limit | first build | 9.066 / 9.240 | 1.15 | 1.30 | 1.12 | 3.55 |
| Mac | limit | repeat, 1 worker | 1.609 / 1.628 | 0.20 | 0.17 | 0.60 | 1.44 |
| Mac | limit | repeat, 4 workers | 0.898 / 0.904 | 0.11 | 0.18 | 0.63 | 1.44 |
| Mac | limit | verify | 0.328 / 0.332 | 0.04 | 0.04 | 0.36 | 0.27 |
| Linux VM | limit | prove | 7.664 / 7.690 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | limit | first build | 8.921 / 8.938 | 1.16 | 1.24 | 1.01 | — |
| Linux VM | limit | repeat, 1 worker | 1.618 / 1.631 | 0.21 | 0.13 | 1.00 | — |
| Linux VM | limit | repeat, 4 workers | 0.859 / 0.871 | 0.11 | 0.14 | 1.00 | — |
| Linux VM | limit | verify | 0.285 / 0.289 | 0.04 | 0.02 | 0.24 | — |

Proving the six client claims with their scheduler
dependencies took 7.893 s at best on the Mac and
7.664 s on Linux. A repeat build with four workers
took 0.904 and 0.871 s at the median, about 11% of
a fresh proof. With one worker the same repeat took
1.628 and 1.631 s. The additional workers traded a
little CPU time for lower latency. Checking saved
evidence alone took 0.332 and 0.289 s at the median.

## A signal and a record of its changes

[The caller](limiting.ml) prepares 262,144 samples, including
both machine limits. It sets the lower threshold to −20,000
and the upper to 20,000. A separate pass calculates the
expected values and identifies the positions that changed.
Every measured batch includes checking the length and all
the values. The benchmark uses a single executable.

- For `limit`, compare a direct map using `min` and `max`
  with a pooled version using branches and a read at the
  current position. The result is an array of integers.
- For `clipped`, compare a direct map with a fresh batch.
  Each change has the original sample inside `Some`. Each
  unchanged sample produces `None`.

Each parallel operation requests up to eight domains at a
grain of 256. The pool is ready before repeated calls to
`limit`. A fresh batch includes starting and joining the
workers. The work differs between the two tasks. Compare
each one with its own direct reference.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | limit | direct | 4.944 / 5.063 | 1.00× | 1.00 | 24.2 | 2.000 | 1.00 |
| Mac | limit | 1 | 5.033 / 5.165 | 0.98× | 1.03 | 24.2 | 2.001 | 1.00 |
| Mac | limit | 2 | 5.783 / 6.237 | 0.82× | 1.62 | 48.7 | 4.002 | 1.36 |
| Mac | limit | 4 | 5.449 / 5.742 | 0.90× | 1.73 | 56.2 | 4.003 | 1.43 |
| Mac | limit | 8 | 5.647 / 5.953 | 0.87× | 2.13 | 59.0 | 4.006 | 1.56 |
| Mac | clipped | direct | 9.006 / 9.228 | 1.00× | 1.00 | 26.0 | 3.578 | 1.00 |
| Mac | clipped | 1 | 9.104 / 9.187 | 1.00× | 1.00 | 24.9 | 3.578 | 1.00 |
| Mac | clipped | 2 | 10.155 / 10.623 | 0.87× | 1.54 | 52.0 | 5.579 | 1.28 |
| Mac | clipped | 4 | 8.171 / 8.633 | 1.08× | 1.68 | 52.3 | 5.580 | 1.24 |
| Mac | clipped | 8 | 7.964 / 8.562 | 1.08× | 2.05 | 61.2 | 5.582 | 1.33 |
| Linux VM | limit | direct | 4.754 / 4.870 | 1.00× | 1.00 | 26.4 | 2.000 | — |
| Linux VM | limit | 1 | 4.810 / 4.966 | 0.97× | 1.03 | 26.3 | 2.001 | — |
| Linux VM | limit | 2 | 6.092 / 6.397 | 0.76× | 1.73 | 32.6 | 4.002 | — |
| Linux VM | limit | 4 | 6.567 / 6.900 | 0.71× | 2.26 | 32.9 | 4.003 | — |
| Linux VM | limit | 8 | 9.123 / 9.496 | 0.51× | 3.92 | 41.3 | 4.006 | — |
| Linux VM | clipped | direct | 7.903 / 8.050 | 1.00× | 1.00 | 26.9 | 3.578 | — |
| Linux VM | clipped | 1 | 7.906 / 8.032 | 0.99× | 1.01 | 26.9 | 3.578 | — |
| Linux VM | clipped | 2 | 10.671 / 10.929 | 0.74× | 1.76 | 32.5 | 5.579 | — |
| Linux VM | clipped | 4 | 9.887 / 10.304 | 0.78× | 2.31 | 33.5 | 5.580 | — |
| Linux VM | clipped | 8 | 11.745 / 12.140 | 0.66× | 3.24 | 40.8 | 5.582 | — |

The Mac spent 5.063 ms at the median on the direct
limiter and 5.953 ms at eight domains. The guest
took 4.870 and 9.496 ms. The eight-domain version
allocated 4.006 MiB against 2.000 MiB directly, used
2.13 and 3.92 times the CPU time and increased peak
memory. The pool removes the need to start a set of
domains for each call. The extra array and the work
to publish the results remain.

On the Mac a direct audit took 9.006 ms at best and
9.228 ms at the median. With four domains it took
8.171 and 8.633 ms. With eight the figures were 7.964
and 8.562 ms. Both scored 1.08× in paired comparisons.
For this input four domains buy most of the time
saving with less CPU and peak memory than eight.
The instruction ratios were 1.24 and 1.33. At four
domains the audit allocated 5.580 MiB and used
52.3 MiB at peak, against 3.578 and 26.0 MiB directly.

On Linux the same audit took 8.050 ms at the median
directly and 12.140 ms at eight domains. The parallel
call used 3.24 times the CPU time. A direct loop is
a reasonable default for both tasks here. Since the
two workloads produce different outputs, their timings
cannot isolate the cost of starting a new batch.

## Reproduce

Read the individual observations.

- build-limit · [Mac](data/build-limit-mac.json) · [Linux](data/build-limit-linux.json)
- limit · [Mac](data/limit-mac.json) · [Linux](data/limit-linux.json)
- clipped · [Mac](data/clipped-mac.json) · [Linux](data/clipped-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build limit --run limit clipped
```

For fresh measurements, start at the root of the measured
commit, `3d886eb9`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-limit.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-limit-$host.json" --program limit --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/limit-$host.json" --program limit \
  --pair clipped "$out/clipped-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
