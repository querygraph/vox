# Can a single pass replace two maps?

[The pipeline](../../examples/pipeline/) maps a function over
a list and then maps another function over its result.
A hand proof permits one traversal whenever both callbacks are
pure, deterministic and total.

Removing the intermediate list saved **6,250,496 bytes** per
batch at every capacity on both systems. The single pass
finished first in 60 of 60 paired rounds on the Mac and
57 of 60 in its Linux guest. At eight domains on the Mac,
the median paired elapsed time was 78.6% of two passes.

## From source to a checked object

Measured [8292bb42](https://github.com/querygraph/vox/commit/8292bb42963ba9e93664fc5ba0bff7d846473a9c)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The module has an automatic proof about length and an authored
proof about the full result of composition. The two programs
in this experiment are both present in the source. Vox checks
their relationship and leaves the choice to the programmer.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | once | prove | 8.114 / 8.822 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | once | first build | 9.709 / 10.614 | 1.19 | 1.44 | 1.47 | 3.84 |
| Mac | once | repeat, 1 worker | 1.955 / 2.019 | 0.24 | 0.23 | 0.51 | 1.55 |
| Mac | once | repeat, 4 workers | 1.044 / 1.118 | 0.13 | 0.25 | 0.68 | 1.57 |
| Mac | once | verify | 0.317 / 0.337 | 0.04 | 0.04 | 0.24 | 0.22 |
| Linux VM | once | prove | 8.250 / 8.602 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | once | first build | 10.512 / 11.088 | 1.30 | 1.32 | 1.07 | — |
| Linux VM | once | repeat, 1 worker | 2.180 / 2.219 | 0.26 | 0.18 | 1.01 | — |
| Linux VM | once | repeat, 4 workers | 1.365 / 1.480 | 0.17 | 0.19 | 1.00 | — |
| Linux VM | once | verify | 0.299 / 0.307 | 0.04 | 0.02 | 0.27 | — |

Checking both proofs from scratch took a median 8.822 seconds
on the Mac and 8.602 seconds in the guest. Both variants
link the same object. There is no separate proof run when
a client switches from one traversal to the other.

## Eliminate an intermediate list

[The client](fusion.ml) prepares lists of 256 optional readings.
Every fifth input is missing. The first callback replaces a gap
with −1. The second maps a negative reading to zero and increments
a nonnegative one. Inputs are small enough that these operations
are total. Check every output against its expected position.

- `once` composes both callbacks and traverses the input once.
- `twice` constructs an intermediate list, then maps over it.

Both pay the same final validation cost.

Each batch assigns 1,024 inputs in chunks of eight. Aurox
0.3.0 supplies the reusable worker pool. The proof covers
the operations on a single input. The surrounding parallel
client and its checks are ordinary native code.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | once | direct | 3.299 / 3.493 | 1.00× | 1.00 | 19.6 | 6.047 | 1.00 |
| Mac | once | 1 | 3.306 / 3.495 | 1.00× | 1.00 | 19.6 | 6.047 | 1.00 |
| Mac | once | 2 | 1.706 / 1.828 | 1.90× | 1.03 | 28.2 | 6.072 | 1.27 |
| Mac | once | 4 | 1.051 / 1.093 | 3.14× | 1.20 | 40.5 | 6.073 | 1.58 |
| Mac | once | 8 | 0.700 / 0.732 | 4.70× | 1.48 | 57.0 | 6.076 | 2.35 |
| Mac | twice | direct | 4.093 / 4.254 | 1.00× | 1.00 | 19.8 | 12.008 | 1.00 |
| Mac | twice | 1 | 4.005 / 4.244 | 1.00× | 1.00 | 19.8 | 12.008 | 1.00 |
| Mac | twice | 2 | 2.221 / 2.264 | 1.88× | 1.05 | 28.4 | 12.033 | 1.10 |
| Mac | twice | 4 | 1.275 / 1.315 | 3.15× | 1.21 | 43.0 | 12.034 | 1.33 |
| Mac | twice | 8 | 0.901 / 0.929 | 4.53× | 1.56 | 62.7 | 12.037 | 1.75 |
| Linux VM | once | direct | 3.924 / 4.159 | 1.00× | 1.00 | 21.8 | 6.047 | — |
| Linux VM | once | 1 | 3.646 / 4.120 | 1.05× | 0.95 | 21.8 | 6.047 | — |
| Linux VM | once | 2 | 2.496 / 3.866 | 1.05× | 1.16 | 29.9 | 6.072 | — |
| Linux VM | once | 4 | 2.955 / 3.982 | 1.09× | 1.37 | 43.8 | 6.073 | — |
| Linux VM | once | 8 | 3.190 / 4.903 | 0.89× | 1.71 | 53.4 | 6.076 | — |
| Linux VM | twice | direct | 5.289 / 5.513 | 1.00× | 1.00 | 21.9 | 12.008 | — |
| Linux VM | twice | 1 | 5.009 / 5.336 | 1.04× | 0.97 | 21.9 | 12.008 | — |
| Linux VM | twice | 2 | 3.746 / 6.421 | 0.85× | 1.18 | 30.4 | 12.033 | — |
| Linux VM | twice | 4 | 4.094 / 4.779 | 1.19× | 1.35 | 45.6 | 12.034 | — |
| Linux VM | twice | 8 | 5.504 / 6.839 | 0.83× | 1.83 | 67.2 | 12.037 | — |

On the Mac the single pass gained 4.70× over direct execution
at eight domains, with 1.48× the CPU time. Peak memory grew
from 19.6 to 57.0 MiB. Saving allocation and reducing peak
memory are different questions.

The Linux guest was busy. Immediately after the run another
container used about seven of the eight virtual CPUs.
At eight domains either traversal beat its own direct time
only once in twelve rounds. Treat these timings as an
observation on a shared machine. They give little information
about scaling on eight idle cores.

In direct execution the single pass took a median 81.6% and
75.8% of the time for two passes on the Mac and guest
respectively, pairing the runs by round. Direct allocation
fell from 12,591,112 to 6,340,616 bytes. Allocation includes
the final list and the checks in both cases.

## Reproduce

Read the individual observations.

- build-once · [Mac](data/build-once-mac.json) · [Linux](data/build-once-linux.json)
- once · [Mac](data/once-mac.json) · [Linux](data/once-linux.json)
- twice · [Mac](data/twice-mac.json) · [Linux](data/twice-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build once --run once twice
```

For fresh measurements, start at the root of the measured
commit, `8292bb42`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-once.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-once-$host.json" --program once --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/once-$host.json" --program once \
  --pair twice "$out/twice-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
