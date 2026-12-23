# How often should I validate the counters?

The [counter module](../../examples/counters/counters.ml)
can safely increment every element when all of them
are strictly below the maximum. The input stays
immutable across calls. What does it cost to repeat
the validation?

For a direct map, checking the same counters once saved
7% of the elapsed time on the Mac and 10% in the guest
in the median pair. The saving assumes the next call
uses the very same input.

## A precondition in the public interface

Measured [7fb4babb](https://github.com/querygraph/vox/commit/7fb4babb9ae0f76413c3ffbc877ab1d21a2d2b35)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Five client claims cover two validators, incrementing
with a direct map, replacing that map with a pooled
worker and unwrapping an array of present readings.
The pooled version also checks 24 scheduler claims.
[Read the contract](../../examples/counters/counters.mli)
or [try a one-element overflow](../../GUIDE.md#can-one-check-protect-every-worker).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | increment | prove | 7.911 / 8.147 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | increment | first build | 9.097 / 9.463 | 1.16 | 1.53 | 1.00 | 3.51 |
| Mac | increment | repeat, 1 worker | 1.639 / 1.693 | 0.21 | 0.31 | 0.29 | 1.40 |
| Mac | increment | repeat, 4 workers | 0.924 / 0.961 | 0.12 | 0.33 | 0.32 | 1.40 |
| Mac | increment | verify | 0.322 / 0.344 | 0.04 | 0.07 | 0.18 | 0.25 |
| Linux VM | increment | prove | 7.618 / 7.752 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | increment | first build | 8.828 / 8.968 | 1.16 | 1.34 | 1.00 | — |
| Linux VM | increment | repeat, 1 worker | 1.511 / 1.536 | 0.20 | 0.19 | 0.69 | — |
| Linux VM | increment | repeat, 4 workers | 0.813 / 0.835 | 0.11 | 0.20 | 0.69 | — |
| Linux VM | increment | verify | 0.271 / 0.275 | 0.04 | 0.03 | 0.17 | — |

A fresh proof took 8.147 s on the Mac and 7.752 s
in the guest at the median. Four workers repeated the
build in 0.961 and 0.835 s. They used slightly more CPU
than one worker. The instruction ratios on the Mac were
the same to two decimal places. Both hosts checked the
saved evidence in under 0.35 s at the median.

## Increment one snapshot repeatedly

[The caller](advancing.ml) prepares 262,144 signed counters
including the minimum integer and one below the maximum.
An independent calculation uses wider arithmetic. Each
batch checks the result length and every value against
that calculation. Each operation reads the same immutable
snapshot. It never feeds the result into the next call.

- `increment` calls `Counters.usable` before the timed
  loop. A single success applies to this snapshot on
  every use.
- `preflight` invokes the very same check at the start
  of **each** measured operation. This includes a full
  sequential traversal on valid inputs.

Use `Counters.increment` directly or run `Counters.batch`
in an existing pool with up to eight domains and grain
256. The validator is explicit caller code in both cases.
The output checks, reuse of the input and placement of
the validation belong to the benchmark.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | increment | direct | 2.199 / 2.238 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | increment | 1 | 2.265 / 2.302 | 0.97× | 1.03 | 14.3 | 2.001 | 1.16 |
| Mac | increment | 2 | 3.378 / 3.639 | 0.64× | 2.12 | 35.7 | 4.002 | 1.86 |
| Mac | increment | 4 | 2.988 / 3.246 | 0.70× | 2.41 | 45.2 | 4.003 | 1.87 |
| Mac | increment | 8 | 3.249 / 3.484 | 0.65× | 3.25 | 50.0 | 4.006 | 1.99 |
| Mac | preflight | direct | 2.383 / 2.415 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | preflight | 1 | 2.456 / 2.509 | 0.96× | 1.04 | 14.3 | 2.001 | 1.15 |
| Mac | preflight | 2 | 3.707 / 3.935 | 0.61× | 2.16 | 40.7 | 4.002 | 1.80 |
| Mac | preflight | 4 | 3.311 / 3.531 | 0.68× | 2.37 | 49.2 | 4.003 | 1.81 |
| Mac | preflight | 8 | 3.485 / 3.929 | 0.62× | 3.25 | 55.9 | 4.006 | 1.95 |
| Linux VM | increment | direct | 1.956 / 2.010 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | increment | 1 | 2.321 / 2.362 | 0.84× | 1.19 | 16.4 | 2.001 | — |
| Linux VM | increment | 2 | 3.484 / 3.725 | 0.55× | 2.47 | 24.7 | 4.002 | — |
| Linux VM | increment | 4 | 3.838 / 4.063 | 0.50× | 3.52 | 31.7 | 4.003 | — |
| Linux VM | increment | 8 | 5.529 / 6.030 | 0.33× | 6.36 | 31.8 | 4.006 | — |
| Linux VM | preflight | direct | 2.155 / 2.214 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | preflight | 1 | 2.526 / 2.554 | 0.87× | 1.15 | 16.4 | 2.001 | — |
| Linux VM | preflight | 2 | 3.668 / 3.994 | 0.57× | 2.35 | 24.6 | 4.002 | — |
| Linux VM | preflight | 4 | 4.258 / 4.433 | 0.50× | 3.40 | 30.8 | 4.003 | — |
| Linux VM | preflight | 8 | 5.424 / 6.243 | 0.36× | 5.85 | 32.6 | 4.006 | — |

Validating once won ten of the twelve direct pairs on
each host. CPU time fell in the same proportion as wall
time. The Mac retired about 8% fewer instructions in
the median direct pair. Each version allocated 2,097,200
bytes for a direct operation.

For this workload I would use the direct map. Every
pair with two or more domains took longer than its own
direct run. The pooled path allocates room for the
worker results as well as the final immutable array,
and the caller still visits every answer in sequence.
The arithmetic per value is just one addition.

For example, after a single validation the eight-domain
pool used 3.25 times the CPU of the direct map on the
Mac and 6.36 times in the guest. Mac instructions nearly
doubled. Peak memory on the Mac rose from 14.3 to
50.0 MiB. The extra pass for a repeated validation had
a smaller effect than this choice of implementation.

## Reproduce

Read the individual observations.

- build-increment · [Mac](data/build-increment-mac.json) · [Linux](data/build-increment-linux.json)
- increment · [Mac](data/increment-mac.json) · [Linux](data/increment-linux.json)
- preflight · [Mac](data/preflight-mac.json) · [Linux](data/preflight-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build increment --run increment preflight
```

For fresh measurements, start at the root of the measured
commit, `7fb4babb`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-increment.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-increment-$host.json" --program increment --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/increment-$host.json" --program increment \
  --pair preflight "$out/preflight-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
