# What happens when eight proofs reread the compiler?

[Our first streaming experiment](INPUTS.md) improved offline
memory but lost all four Linux comparisons on a fresh project.
Compiling 44 modules requires additional work. Before a fresh
proof can be published, Vox identifies the installed compiler
and its libraries again.

The new driver finished a fresh build first in all eight
pairs. In a separate test with the stores held fixed it used
less peak memory in all 24 offline pairs. Both drivers
produced the same native objects and claims on each system.

## One buffer per group

On the Linux guest this step read 1,021 files containing
349,192,702 bytes in total. Sending a separate task to the
executor for each file made many small jobs and allocations.
Reading the largest archives in 64 KiB blocks meant many
trips through the interpreter at the same time as seven
other groups of proof workers.

[The new driver](https://github.com/querygraph/vox/commit/07bd6f1eaba8df7b6d5b19e7501cf3ef1308a492)
sorts the tool files by size, divides them among the available
workers in turn and gives each group a private MiB of space.
A worker reads its files in order. It starts a new digest
for each file, even at the same size and timestamp. Nothing
carries a result from one audit into another. The separate
check of the driver's own source files keeps its private
256 KiB buffer.

The [reference](https://github.com/querygraph/vox/commit/b75b5087249f080dedc52bffe8562cec8721fb17)
is the shared-reader revision, the same starting point used
in the first streaming trial. We measured the reference again
alongside the change. Both drivers had to reproduce the same
checked statements, dependency and library identities and
native objects from the workbook.

## Four builds and twelve more audits per driver

We used [the same 44 modules](WORKBOOK.md), toolchains and
eight jobs. We measured the systems separately. In each of
four rounds per system, both drivers started from an empty
store, checked a second time, verified offline and rebuilt
the three targets affected by editing a proof. We alternated
the order, with each driver going first twice.

The last three rows on each system describe an independent
experiment. Build two new stores, one per driver. Keep them
fixed, then verify them offline in twelve alternating pairs.
A new process ran each command. We audited its results against
the identities from the first experiment after stopping
the clock.

The entries give the minimum and median. The ratios are the
median of the current value divided by its reference in the
same round. Peak memory is the largest resident set of a
process. Instructions are in billions. Host counters on the
Mac exclude the proof tools in Docker. Wall time includes
them. A dash marks an unavailable instruction counter.

### macOS

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 114.183 / 116.759 | 266.547 / 278.902 | 526.332 / 539.619 | 911.224 / 917.340 |
| cold | current | 85.160 / 97.182 | 231.800 / 245.432 | 478.902 / 489.709 | 861.773 / 868.278 |
| cold | ratio | 0.805 | 0.879 | 0.905 | 0.946 |
| repeat | reference | 4.067 / 4.395 | 4.859 / 5.228 | 104.648 / 172.176 | 38.506 / 38.534 |
| repeat | current | 4.164 / 4.344 | 4.819 / 5.013 | 73.367 / 96.850 | 37.795 / 37.859 |
| repeat | ratio | 0.996 | 0.961 | 0.495 | 0.982 |
| offline | reference | 3.432 / 3.573 | 3.419 / 3.565 | 76.590 / 116.141 | 28.280 / 28.300 |
| offline | current | 3.426 / 3.612 | 3.418 / 3.592 | 67.602 / 79.521 | 28.019 / 28.033 |
| offline | ratio | 1.011 | 1.009 | 0.708 | 0.991 |
| edit | reference | 14.439 / 15.373 | 26.821 / 27.065 | 251.637 / 258.051 | 98.961 / 99.527 |
| edit | current | 12.151 / 13.472 | 24.722 / 24.932 | 182.402 / 185.160 | 95.148 / 95.824 |
| edit | ratio | 0.912 | 0.920 | 0.722 | 0.961 |
| offline, fixed | reference | 3.930 / 5.445 | 3.919 / 5.314 | 135.508 / 238.658 | 28.255 / 28.416 |
| offline, fixed | current | 3.956 / 4.898 | 3.944 / 4.645 | 67.508 / 118.715 | 27.985 / 28.060 |
| offline, fixed | ratio | 0.962 | 0.960 | 0.494 | 0.988 |

### Linux

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 161.642 / 175.557 | 427.494 / 460.409 | 484.191 / 485.893 | — |
| cold | current | 130.207 / 131.033 | 349.389 / 355.145 | 447.652 / 469.951 | — |
| cold | ratio | 0.772 | 0.792 | 0.970 | — |
| repeat | reference | 7.035 / 8.440 | 8.212 / 9.514 | 121.750 / 122.094 | — |
| repeat | current | 5.173 / 5.348 | 5.972 / 6.100 | 121.582 / 121.725 | — |
| repeat | ratio | 0.628 | 0.631 | 0.997 | — |
| offline | reference | 5.289 / 6.924 | 5.287 / 6.913 | 45.395 / 47.027 | — |
| offline | current | 4.085 / 4.249 | 4.078 / 4.222 | 36.480 / 36.543 | — |
| offline | ratio | 0.608 | 0.608 | 0.777 | — |
| edit | reference | 21.606 / 27.122 | 37.046 / 47.760 | 165.703 / 167.773 | — |
| edit | current | 17.999 / 20.963 | 32.649 / 36.974 | 141.555 / 141.799 | — |
| edit | ratio | 0.736 | 0.754 | 0.846 | — |
| offline, fixed | reference | 4.839 / 4.966 | 4.835 / 4.956 | 44.117 / 45.277 | — |
| offline, fixed | current | 3.842 / 4.136 | 3.833 / 4.127 | 36.426 / 36.588 | — |
| offline, fixed | ratio | 0.831 | 0.831 | 0.808 | — |

## What changed in practice?

The paired cold time ratio was 0.805 on the Mac and 0.772
on Linux, with CPU ratios of 0.879 and 0.792. The host
instruction ratio on the Mac was 0.946. We can keep the
memory saving without the cold regression we saw in the
[first experiment](INPUTS.md).

The guest was busy during part of these trials. In
particular, the reference took longer to build here than in
the earlier experiment. Compare the two drivers inside
each pair. The magnitude of a speedup can change with load.
We cannot multiply the ratios from different experiments
to predict a speedup relative to an older release.

The offline checks in the four build pairs split evenly
on the Mac. In the twelve fixed-store pairs the new code
was quicker eight times. The guest saw twelve time wins.
Peak memory was more consistent than elapsed time. The
fixed-store median peak fell from 238.7 to 118.7 MiB on
the Mac and from 45.3 to 36.6 MiB on Linux. Individual Mac
runs varied widely, but each pair favored the change.
On both systems we still read every input of every module.

## Reproduce

The raw observations cover the [Mac builds](data/group-mac.json),
[Mac audits](data/group-repeat-mac.json), [Linux builds](data/group-linux.json)
and [Linux audits](data/group-repeat-linux.json).
From the checkout with this report, regenerate both tables.
Keep the chain of reference drivers in order.

```sh
export PYTHONPATH="$PWD/vox"
dir=benchmarks/programs
for sys in mac linux ; do
  python3 -B "$dir/workbook_report.py" \
    "$dir/data/group-$sys.json" \
    --baseline "$dir/data/preparation-$sys.json" \
    --baseline "$dir/data/workbook-$sys.json" \
    --repeat "$dir/data/group-repeat-$sys.json"
done
```

For a fresh comparison, use revision `07bd6f1eaba8` with
[AnTT configured](../../GUIDE.md#configure-antt-once). Run
from the root on each host separately.

```sh
set -eu
export PYTHONPATH="$PWD/vox" LEANOX_MAX_DOMAINS=8
dir=benchmarks/programs
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-inputs.XXXXXXXX")
mkdir "$out/ref"
git archive b75b5087249f | tar xf - -C "$out/ref"
python3 -B "$dir/workbook_cost.py" "$out/group.json" \
  --rounds 4 --jobs 8 --reference "$out/ref"
python3 -B "$dir/workbook_repeat.py" "$out/group-repeat.json" \
  --reference "$out/ref" --baseline "$out/group.json"
printf '%s\n' "$out"
```
