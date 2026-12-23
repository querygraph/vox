# Can I remove the copy?

[The original loop](../../examples/negative/negative.ml)
inverts pixels into a new array and copies it to make the
result immutable. Both replacements agree with that loop
on every input. [Break one and run the counterexample](../../GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel).

The direct map cut allocation in half on both hosts.
For speed, the original loop won all twelve pairs
on the Mac. The two split their Linux pairs evenly.
The pool never beat either direct version.

## Checking a replacement

Measured [b1ba84c1](https://github.com/querygraph/vox/commit/b1ba84c15ab674cd0b67387b0bb35bedc1ef773c)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Four program claims cover the pixel predicate, the
original loop and two comparisons. The last comparison
covers all supported settings of a worker pool. The
combined module also uses 24 scheduler claims. Neither
replacement calls the original as a test at run time.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | inverse | prove | 8.174 / 8.349 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | inverse | first build | 9.524 / 9.716 | 1.16 | 1.58 | 1.00 | 3.54 |
| Mac | inverse | repeat, 1 worker | 1.661 / 1.681 | 0.20 | 0.35 | 0.29 | 1.41 |
| Mac | inverse | repeat, 4 workers | 0.934 / 0.953 | 0.11 | 0.36 | 0.32 | 1.41 |
| Mac | inverse | verify | 0.345 / 0.348 | 0.04 | 0.08 | 0.18 | 0.28 |
| Linux VM | inverse | prove | 8.086 / 8.306 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | inverse | first build | 9.215 / 9.630 | 1.16 | 1.34 | 1.00 | — |
| Linux VM | inverse | repeat, 1 worker | 1.643 / 1.659 | 0.20 | 0.19 | 0.67 | — |
| Linux VM | inverse | repeat, 4 workers | 0.923 / 0.938 | 0.11 | 0.20 | 0.67 | — |
| Linux VM | inverse | verify | 0.360 / 0.366 | 0.04 | 0.04 | 0.16 | — |

The two checkers verified the full comparison in
a median of 8.349 seconds on the Mac and 8.306 on
Linux. A first build also checked the saved evidence
and took about 9.7 seconds. Repeating the build with
four workers took less than a second on each host.
Offline verification by itself took less than
0.4 seconds and used the recorded tool identity.

## Where the arrays go

[The driver](negative_image.ml) prepares 262,144 pixels,
including both machine bounds. It computes an independent
answer in 64-bit arithmetic before the clock starts.
Every timed batch checks the length and every value.

- `inverse` uses the private loop as the direct baseline.
- `inverted` uses the immutable map as the direct baseline.
- The two series call the same pool function at every
  positive job count, with a grain of 256. At one domain
  it takes the inline path. Higher capacities share the
  work across domains.

The two direct timings compare different implementations.
The other rows repeat the same calculation. Each speed
column compares against that series' own direct time.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | inverse | direct | 2.132 / 2.223 | 1.00× | 1.00 | 14.2 | 4.000 | 1.00 |
| Mac | inverse | 1 | 4.556 / 4.642 | 0.47× | 2.11 | 14.3 | 2.001 | 1.94 |
| Mac | inverse | 2 | 4.027 / 4.559 | 0.49× | 3.22 | 35.7 | 4.002 | 2.60 |
| Mac | inverse | 4 | 3.309 / 3.582 | 0.61× | 3.53 | 43.1 | 4.003 | 2.63 |
| Mac | inverse | 8 | 3.350 / 3.612 | 0.63× | 4.44 | 54.9 | 4.006 | 2.75 |
| Mac | inverted | direct | 2.814 / 2.893 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | inverted | 1 | 4.551 / 4.637 | 0.62× | 1.60 | 14.3 | 2.001 | 1.74 |
| Mac | inverted | 2 | 4.121 / 4.503 | 0.65× | 2.41 | 32.6 | 4.002 | 2.32 |
| Mac | inverted | 4 | 3.392 / 3.670 | 0.80× | 2.67 | 49.1 | 4.003 | 2.35 |
| Mac | inverted | 8 | 3.358 / 3.536 | 0.83× | 3.38 | 51.9 | 4.006 | 2.44 |
| Linux VM | inverse | direct | 2.625 / 2.733 | 1.00× | 1.00 | 16.4 | 4.000 | — |
| Linux VM | inverse | 1 | 4.408 / 4.473 | 0.61× | 1.65 | 16.5 | 2.001 | — |
| Linux VM | inverse | 2 | 4.622 / 4.890 | 0.56× | 2.72 | 26.4 | 4.002 | — |
| Linux VM | inverse | 4 | 4.727 / 4.954 | 0.55× | 3.64 | 29.7 | 4.003 | — |
| Linux VM | inverse | 8 | 6.636 / 7.239 | 0.37× | 6.52 | 35.2 | 4.006 | — |
| Linux VM | inverted | direct | 2.659 / 2.760 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | inverted | 1 | 4.411 / 4.533 | 0.61× | 1.65 | 16.5 | 2.001 | — |
| Linux VM | inverted | 2 | 4.743 / 4.909 | 0.56× | 2.71 | 26.5 | 4.002 | — |
| Linux VM | inverted | 4 | 4.690 / 5.097 | 0.54× | 3.71 | 30.7 | 4.003 | — |
| Linux VM | inverted | 8 | 6.869 / 7.223 | 0.38× | 6.47 | 35.2 | 4.006 | — |

The map allocated 2,097,160 bytes for the result.
The private array and its immutable copy accounted for
exactly twice that, 4,194,320 bytes. Peak resident
memory includes other live data and the runtime.

Removing the extra array also changed the pixel
calculation. The comparison measures both changes
together. The median paired ratio for loop time over
map time was 0.765 on the Mac and 1.002 in the guest.
On the Mac the loop executed fewer instructions in
every pair, with a median instruction ratio of 0.893.

Eight domains spent 4.44 times the CPU time of the
loop on the Mac and 6.52 times in the guest. With
the input and grain used here, splitting this small
calculation and assembling a result cost more than
the workers saved. Every batch also included a scan
to compare the answer.

## Reproduce

Read the individual observations.

- build-inverse · [Mac](data/build-inverse-mac.json) · [Linux](data/build-inverse-linux.json)
- inverse · [Mac](data/inverse-mac.json) · [Linux](data/inverse-linux.json)
- inverted · [Mac](data/inverted-mac.json) · [Linux](data/inverted-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build inverse --run inverse inverted
```

For fresh measurements, start at the root of the measured
commit, `b1ba84c1`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-inverse.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-inverse-$host.json" --program inverse --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/inverse-$host.json" --program inverse \
  --pair inverted "$out/inverted-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
