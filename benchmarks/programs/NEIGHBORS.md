# What does each neighbor cost?

[The signal module](../../examples/signal/) measures changes
between adjacent readings. [The Guide](../../GUIDE.md#where-is-the-previous-reading)
starts with a magnitude that can overflow on one machine value.

Using an existing theorem cut more than 630,000 bytes of
generated AnTT from this module. The native object stayed
identical. The shorter proof took less time to generate and
check in all twelve pairs across both machines.

## From source to a checked object

Measured [6c734a0b](https://github.com/querygraph/vox/commit/6c734a0bd817d43a1086d76227a24595899975ac)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The module checks clipping, the range of a change, arithmetic
and index safety in two pooled functions. Its proof handles
the first and last positions as well as empty inputs.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | prior | prove | 9.738 / 9.851 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | prior | first build | 11.174 / 11.274 | 1.15 | 1.29 | 1.35 | 3.57 |
| Mac | prior | repeat, 1 worker | 1.874 / 1.893 | 0.19 | 0.17 | 0.69 | 1.45 |
| Mac | prior | repeat, 4 workers | 1.062 / 1.073 | 0.11 | 0.18 | 0.77 | 1.44 |
| Mac | prior | verify | 0.394 / 0.402 | 0.04 | 0.04 | 0.38 | 0.28 |
| Linux VM | prior | prove | 9.921 / 10.078 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | prior | first build | 11.720 / 11.862 | 1.18 | 1.23 | 1.00 | — |
| Linux VM | prior | repeat, 1 worker | 1.999 / 2.032 | 0.20 | 0.13 | 0.71 | — |
| Linux VM | prior | repeat, 4 workers | 1.160 / 1.206 | 0.12 | 0.13 | 0.71 | — |
| Linux VM | prior | verify | 0.389 / 0.400 | 0.04 | 0.02 | 0.16 | — |

The fresh proof for both directions took a median 9.851 s
on Mac and 10.078 s in the guest. Repeating an unchanged
build with four workers took 1.073 s and 1.206 s. Verifying
the local record took 0.402 s and 0.400 s. The next
experiment starts fresh each time.

## Apply a proved bound at a call

The worker calls `change` on two integers. Expanding its body
again means considering both clipping operations, both signs
of the difference and the assertion at every call. The newer
proof uses the theorem for `change` once its arguments have
been evaluated and their bounds established. This works when
the entire remaining obligation is the integer bound of the
result. Stronger promises and calls with preconditions need
their own checks.

The [paired experiment](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/safety_cost.py) used the new reader
and the same signal source throughout. Change just the two
proof modules between [the earlier implementation](https://github.com/querygraph/vox/commit/3a85235910433001b5f22d1310976b482b8ab0b5)
and [this version](https://github.com/querygraph/vox/commit/6c734a0bd817d43a1086d76227a24595899975ac).
In six rounds per host, alternate which goes first and use
a fresh output directory for every proof. Require identical
program definitions, statements, support files, proof tools
and native objects on the same host. Check every result with
both kernels. Wall time includes checking the generated proof.
Each ratio divides the cost of applying the bound by the cost
of expansion in the same round. The table shows medians of
these ratios. Lower is better.

| Host | Repeated calculations, s min / median | Applied bounds, s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | 11.298 / 11.372 | 9.709 / 9.819 | 0.865 | 0.969 | 0.998 | 0.785 |
| Linux VM | 11.060 / 11.575 | 9.726 / 9.955 | 0.869 | 0.894 | 0.668 | — |

The generated `Code.antt` fell from 843,075 to 209,430
bytes on both hosts, a 75.2% reduction. Applying the
earlier theorem won all twelve pairs. It cut median
paired wall time by 13.5% on Mac and 13.1% in the guest.
The guest used about a third less peak memory. The Mac
process saw little change in peak memory. Its counters
exclude the work done by the kernels inside the guest.

See the [Mac observations](data/sharing-mac.json) and
[Linux observations](data/sharing-linux.json). To repeat the
comparison, start from the measured checkout, configure
AnTT and use a clone containing both commits.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
base=$(mktemp -d)
git archive 3a85235910433001b5f22d1310976b482b8ab0b5 \
  vox/machine_goal.py vox/machine_proof.py | tar xf - -C "$base"
python3 -B benchmarks/programs/safety_cost.py "$base/sharing.json" \
  --before "$base" --rounds 6
```

## Compare changes in either direction

[The driver](neighbors.ml) builds an immutable signal of
262,144 integers including the two machine extremes. A
reference loop over adjacent pairs computes every expected
answer before timing. It uses explicit conditionals to
clip and subtract.

- `prior` compares each reading with its predecessor. The
  first difference is zero.
- `ahead` compares each reading with its successor. The
  last difference is zero.

The two direct loops also use the checked scalar function.
Both pooled calls request eight jobs with a grain of 256.
Every version allocates a new result and checks every element
against the reference during timing.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | prior | direct | 3.987 / 4.101 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | prior | 1 | 3.929 / 4.053 | 1.03× | 0.97 | 14.3 | 2.001 | 1.01 |
| Mac | prior | 2 | 11.143 / 12.903 | 0.32× | 4.46 | 59.7 | 8.002 | 4.53 |
| Mac | prior | 4 | 9.025 / 9.196 | 0.45× | 4.52 | 83.2 | 8.003 | 4.15 |
| Mac | prior | 8 | 7.813 / 8.426 | 0.49× | 5.43 | 86.4 | 8.006 | 4.27 |
| Mac | ahead | direct | 4.247 / 4.405 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | ahead | 1 | 4.032 / 4.215 | 1.05× | 0.95 | 14.3 | 2.001 | 1.05 |
| Mac | ahead | 2 | 11.534 / 12.633 | 0.35× | 4.13 | 60.7 | 8.002 | 4.55 |
| Mac | ahead | 4 | 8.979 / 9.297 | 0.47× | 4.31 | 81.2 | 8.003 | 4.22 |
| Mac | ahead | 8 | 8.092 / 8.383 | 0.53× | 4.99 | 80.8 | 8.006 | 4.31 |
| Linux VM | prior | direct | 3.803 / 4.092 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | prior | 1 | 3.767 / 4.054 | 0.99× | 1.01 | 16.4 | 2.001 | — |
| Linux VM | prior | 2 | 12.652 / 12.911 | 0.32× | 4.57 | 38.5 | 8.002 | — |
| Linux VM | prior | 4 | 13.406 / 15.031 | 0.27× | 6.16 | 52.4 | 8.003 | — |
| Linux VM | prior | 8 | 14.726 / 17.068 | 0.23× | 7.96 | 64.8 | 8.006 | — |
| Linux VM | ahead | direct | 4.089 / 4.298 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | ahead | 1 | 3.867 / 4.099 | 1.07× | 0.94 | 16.4 | 2.001 | — |
| Linux VM | ahead | 2 | 12.685 / 13.269 | 0.33× | 4.35 | 38.6 | 8.002 | — |
| Linux VM | ahead | 4 | 13.939 / 15.066 | 0.29× | 5.83 | 51.0 | 8.003 | — |
| Linux VM | ahead | 8 | 15.683 / 18.299 | 0.25× | 7.60 | 65.9 | 8.006 | — |

Going backwards was a little cheaper in the direct loop.
The median time ratio of prior to ahead was 0.934 on Mac
and 0.927 on Linux. The first won twelve direct pairs on
Mac and eleven in the guest. At eight domains the ratio was
1.003 on Mac with six wins each. The corresponding figure
in the guest was 0.962 with seven wins for `prior`.

Both directions allocated 2,097,232 bytes directly and
8,394,864 bytes with eight domains on either machine.
At eight domains, CPU time for the prior and ahead cases
was 5.43 and 4.99 times direct on Mac. The instruction
ratios were 4.27 and 4.31. Guest CPU ratios were 7.96 and
7.60. A direct loop beat multiple domains in all 144
comparisons. Use the direction the application needs and
measure the cost of collecting a batch before adding
workers.

## Reproduce

Read the individual observations.

- build-prior · [Mac](data/build-prior-mac.json) · [Linux](data/build-prior-linux.json)
- prior · [Mac](data/prior-mac.json) · [Linux](data/prior-linux.json)
- ahead · [Mac](data/ahead-mac.json) · [Linux](data/ahead-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build prior --run prior ahead
```

For fresh measurements, start at the root of the measured
commit, `6c734a0b`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-prior.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-prior-$host.json" --program prior --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/prior-$host.json" --program prior \
  --pair ahead "$out/ahead-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
