# What does correcting signed levels cost?

A [gauge](../../examples/sensors/gauge.ml) replaces negative
levels with zero. It preserves the other levels and the station
identifier. [A client](../../examples/sensors/survey.ml) runs
the correction or checks its nonnegativity in a worker pool.
Follow the [two proofs in the Guide](../../GUIDE.md#which-readings-should-we-keep).

The records cost exactly 3 MiB more to allocate than the
answers to the sign test. If you need the readings, keep
the records. For either job a direct loop beat every
multidomain run on both systems.

## From source to a checked object

Measured [6378ae53](https://github.com/querygraph/vox/commit/6378ae53ffcadd873bd80af163bab4a472dd82d9)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The provider has an automatic proof for the nine pairs of signs
and a handwritten law for the exact record. Both appear under
`Provider` alongside two worker and 24 scheduler statements.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | clamp | prove | 9.233 / 9.305 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | clamp | first build | 10.630 / 10.949 | 1.16 | 1.32 | 1.40 | 3.20 |
| Mac | clamp | repeat, 1 worker | 1.779 / 1.819 | 0.19 | 0.16 | 0.49 | 1.20 |
| Mac | clamp | repeat, 4 workers | 1.008 / 1.033 | 0.11 | 0.19 | 0.64 | 1.21 |
| Mac | clamp | verify | 0.323 / 0.333 | 0.04 | 0.03 | 0.25 | 0.19 |
| Linux VM | clamp | prove | 9.064 / 9.564 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | clamp | first build | 11.175 / 12.111 | 1.23 | 1.30 | 1.08 | — |
| Linux VM | clamp | repeat, 1 worker | 1.966 / 2.062 | 0.22 | 0.14 | 1.00 | — |
| Linux VM | clamp | repeat, 4 workers | 1.345 / 1.380 | 0.15 | 0.17 | 1.00 | — |
| Linux VM | clamp | verify | 0.292 / 0.332 | 0.03 | 0.02 | 0.29 | — |

A fresh proof took a median 9.305 s on the Mac and 9.564 s
in the guest. A four-worker rebuild took 1.033 s and
1.380 s. Checking the evidence offline took 0.333 s and
0.332 s. Both clients share the two proofs about the gauge.

## Returning a record or a Boolean

[The harness](sensors.ml) supplies 262,144 readings, half
negative. A batch requests eight domains with a grain of
256. `clamp` returns the corrected records. We examine every
identifier and level. `clean` asks the same function for a
record but exposes only a Boolean at each position. We
examine each Boolean.

The direct loop uses `Iarray.init` with the same element
function. Timed parallel loops call the checked exports with
a pool prepared before timing. Allocation samples include
starting and closing a pool and one cold batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | clamp | direct | 12.394 / 12.772 | 1.00× | 1.00 | 26.3 | 5.000 | 1.00 |
| Mac | clamp | 1 | 12.486 / 12.773 | 0.99× | 1.01 | 26.3 | 5.001 | 1.00 |
| Mac | clamp | 2 | 21.052 / 22.910 | 0.56× | 2.40 | 78.8 | 11.002 | 2.02 |
| Mac | clamp | 4 | 18.635 / 19.507 | 0.66× | 2.63 | 97.2 | 11.003 | 2.09 |
| Mac | clamp | 8 | 17.367 / 17.733 | 0.71× | 3.08 | 95.9 | 11.006 | 2.15 |
| Mac | clean | direct | 3.880 / 4.014 | 1.00× | 1.00 | 26.3 | 2.000 | 1.00 |
| Mac | clean | 1 | 4.070 / 4.244 | 0.95× | 1.05 | 26.3 | 2.001 | 0.99 |
| Mac | clean | 2 | 13.704 / 14.477 | 0.28× | 5.04 | 69.7 | 8.002 | 3.81 |
| Mac | clean | 4 | 10.284 / 10.714 | 0.37× | 4.96 | 88.7 | 8.003 | 3.57 |
| Mac | clean | 8 | 9.382 / 9.789 | 0.41× | 5.83 | 88.1 | 8.006 | 3.81 |
| Linux VM | clamp | direct | 11.675 / 12.225 | 1.00× | 1.00 | 28.3 | 5.000 | — |
| Linux VM | clamp | 1 | 11.793 / 12.197 | 0.99× | 1.01 | 28.3 | 5.001 | — |
| Linux VM | clamp | 2 | 21.139 / 22.150 | 0.56× | 2.44 | 65.0 | 11.002 | — |
| Linux VM | clamp | 4 | 19.183 / 20.514 | 0.61× | 2.92 | 67.8 | 11.003 | — |
| Linux VM | clamp | 8 | 23.786 / 24.836 | 0.50× | 4.37 | 75.9 | 11.006 | — |
| Linux VM | clean | direct | 3.675 / 3.818 | 1.00× | 1.00 | 28.5 | 2.000 | — |
| Linux VM | clean | 1 | 3.691 / 3.842 | 0.99× | 1.01 | 28.5 | 2.001 | — |
| Linux VM | clean | 2 | 12.929 / 13.488 | 0.28× | 5.06 | 49.5 | 8.002 | — |
| Linux VM | clean | 4 | 10.481 / 10.643 | 0.36× | 5.33 | 52.1 | 8.003 | — |
| Linux VM | clean | 8 | 13.057 / 14.064 | 0.27× | 8.74 | 63.2 | 8.006 | — |

Of 262,144 inputs, 131,072 need a new record. Each record
has two fields and a header, for 24 bytes on these systems.
That accounts for the full 3,145,728-byte difference at
every capacity. The direct Boolean loop allocated just over
2 MiB, enough for the answer array. A temporary reading
inside the test need never reach the heap.

In paired direct runs, returning the records took a median
3.185 times as long on the Mac and 3.193 times in the guest.
At eight domains the ratios fell to 1.839 and 1.750. Both
jobs now pay for distributing work and collecting answers
in order, with about 6 MiB of extra allocation each.
At eight domains the sign check used 5.83 times the CPU
time of the direct check on the Mac and 8.74 times in the
guest. We would run this batch directly.

## Reproduce

Read the individual observations.

- build-clamp · [Mac](data/build-clamp-mac.json) · [Linux](data/build-clamp-linux.json)
- clamp · [Mac](data/clamp-mac.json) · [Linux](data/clamp-linux.json)
- clean · [Mac](data/clean-mac.json) · [Linux](data/clean-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build clamp --run clamp clean
```

For fresh measurements, start at the root of the measured
commit, `6378ae53`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-clamp.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-clamp-$host.json" --program clamp --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/clamp-$host.json" --program clamp \
  --pair clean "$out/clean-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
