# Where does the window start?

[The display](../../examples/window/) keeps the most recent
nonnegative readings and replaces the rest with zero.
[Check the direct code first](../../GUIDE.md#can-i-check-the-loop-i-already-have),
then add a pool with the same rule for the answer at each
position.

For this window the direct initializer won every round
against the map and against every pool size on both
systems. Compute the position first. More than half the
readings can be blanked without fetching their values.

## From source to a checked object

Measured [200d6860](https://github.com/querygraph/vox/commit/200d686072b3fde211426ab9a11025fe90bf52af)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Seven claims cover the two direct windows, a map that clips
all the readings and the four scalar functions. Adding
`together` adds one client claim and 24 scheduler claims.
All eight client proofs are generated. This measures the
whole module, including the pool.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | recent | prove | 8.204 / 8.399 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | recent | first build | 9.540 / 9.730 | 1.16 | 1.30 | 1.20 | 3.53 |
| Mac | recent | repeat, 1 worker | 1.705 / 1.733 | 0.21 | 0.17 | 0.60 | 1.42 |
| Mac | recent | repeat, 4 workers | 0.967 / 0.981 | 0.12 | 0.18 | 0.63 | 1.42 |
| Mac | recent | verify | 0.381 / 0.384 | 0.05 | 0.04 | 0.38 | 0.30 |
| Linux VM | recent | prove | 8.102 / 8.176 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | recent | first build | 9.469 / 9.561 | 1.17 | 1.23 | 1.00 | — |
| Linux VM | recent | repeat, 1 worker | 1.729 / 1.744 | 0.21 | 0.13 | 0.92 | — |
| Linux VM | recent | repeat, 4 workers | 0.936 / 0.948 | 0.12 | 0.14 | 0.93 | — |
| Linux VM | recent | verify | 0.350 / 0.352 | 0.04 | 0.03 | 0.24 | — |

On the Mac a fresh proof took 8.204 s at best and
8.399 s at the median. On Linux the figures were
8.102 and 8.176 s. Repeating the build with four workers
took about 12% of the fresh proof time in both places.
The median wait dropped from 1.733 s with one worker
to 0.981 s with four on the Mac and from 1.744 to
0.948 s on Linux. The extra workers reduced elapsed
time with a small increase in CPU time. Verifying
existing evidence took less than 0.4 s at the median.

## Select 100,000 readings from a history of 262,144

[The native caller](histories.ml) supplies the same count
and the same signed readings to all three verified entry
points. The output has the length of the whole history.
Every timed batch checks the length and every element against
a reference that uses the known first retained index, 162,144.
The array includes both machine extremes.

- In `recent` the direct call uses `Iarray.mapi`. Its callback
  gets an input value even for a position it will blank.
- In `positions` the direct call uses `Iarray.init`. It reads
  the input only in the branch where the reading matters.
- With one, two, four and eight domains, both measurements
  call `Window.together` in the same executable. It accepts up
  to eight jobs at a grain of 256. Each call at one domain
  takes the library's inline path.

Repeated measurements of the pooled path are a control.
Each speed compares against the direct version in the same
round of that workload. A different speed ratio can come
from changing the direct loop.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | recent | direct | 2.729 / 2.799 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | recent | 1 | 2.681 / 2.777 | 1.01× | 0.99 | 14.3 | 2.001 | 0.93 |
| Mac | recent | 2 | 3.517 / 3.879 | 0.73× | 1.89 | 38.7 | 4.002 | 1.46 |
| Mac | recent | 4 | 3.237 / 3.482 | 0.80× | 2.10 | 48.2 | 4.003 | 1.48 |
| Mac | recent | 8 | 3.230 / 3.616 | 0.78× | 2.72 | 49.9 | 4.006 | 1.58 |
| Mac | positions | direct | 2.376 / 2.481 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | positions | 1 | 2.754 / 2.806 | 0.88× | 1.13 | 14.3 | 2.001 | 1.16 |
| Mac | positions | 2 | 3.675 / 3.863 | 0.64× | 2.19 | 39.7 | 4.002 | 1.82 |
| Mac | positions | 4 | 3.134 / 3.381 | 0.72× | 2.41 | 44.2 | 4.003 | 1.86 |
| Mac | positions | 8 | 3.281 / 3.620 | 0.68× | 3.09 | 50.8 | 4.006 | 1.96 |
| Linux VM | recent | direct | 2.633 / 2.684 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | recent | 1 | 2.560 / 2.619 | 1.03× | 0.97 | 16.4 | 2.001 | — |
| Linux VM | recent | 2 | 3.932 / 4.127 | 0.65× | 2.13 | 26.6 | 4.002 | — |
| Linux VM | recent | 4 | 4.498 / 4.807 | 0.57× | 3.12 | 29.8 | 4.003 | — |
| Linux VM | recent | 8 | 6.715 / 7.123 | 0.38× | 5.96 | 35.2 | 4.006 | — |
| Linux VM | positions | direct | 2.077 / 2.171 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | positions | 1 | 2.547 / 2.642 | 0.82× | 1.22 | 16.5 | 2.001 | — |
| Linux VM | positions | 2 | 3.916 / 4.081 | 0.53× | 2.63 | 26.5 | 4.002 | — |
| Linux VM | positions | 4 | 4.446 / 4.736 | 0.46× | 3.88 | 30.9 | 4.003 | — |
| Linux VM | positions | 8 | 6.523 / 7.210 | 0.30× | 7.25 | 35.4 | 4.006 | — |

The direct initializer took 2.376 ms at best and
2.481 ms at the median on the Mac. On Linux it took
2.077 and 2.171 ms. Compare the two direct runs in
each round. The median ratios of initializer time to
map time were 0.878 on the Mac and 0.806 in the guest.
CPU time moved in the same proportion. The Mac counted
about 20% fewer instructions. Both direct loops allocated
2 MiB and had nearly identical peak memory.

With eight domains, the pool allocated 4.006 MiB on both
systems. Compared with the direct initializer it used
3.09 times the CPU time on the Mac and 7.25 times in
the guest. Peak memory went from 14.3 to 50.8 MiB on
the Mac and from 16.5 to 35.4 MiB on Linux. The Mac
counted 1.96 times as many instructions. The two sets
of pool measurements at each capacity agreed within
3% in paired median time. No run with two or more
domains beat either direct loop.

The code to clean a value is just a comparison with zero.
Try a heavier transformation before assuming the same
ordering for another program.

## Reproduce

Read the individual observations.

- build-recent · [Mac](data/build-recent-mac.json) · [Linux](data/build-recent-linux.json)
- recent · [Mac](data/recent-mac.json) · [Linux](data/recent-linux.json)
- positions · [Mac](data/positions-mac.json) · [Linux](data/positions-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build recent --run recent positions
```

For fresh measurements, start at the root of the measured
commit, `200d6860`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-recent.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-recent-$host.json" --program recent --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/recent-$host.json" --program recent \
  --pair positions "$out/positions-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
