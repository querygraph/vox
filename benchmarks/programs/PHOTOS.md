# Can a pool earn its keep?

[The photos module](../../examples/photos/photos.ml)
checks grayscale frames and returns their negatives.
The [three public operations](../../examples/photos/photos.mli)
agree on a range for valid pixels, the rejection case
and a result predicate for each output position.

At eight domains the pool saved about 5% of elapsed
time on the Mac and 24% in the guest compared with
starting workers for each frame. The direct map still
beat both implementations in every pair with two or
more domains.

## Check the worker, caller and pool

Measured [91d718d2](https://github.com/querygraph/vox/commit/91d718d23045725ac0f2835e0cc8e970f4204a2f)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Vox checks eight client claims and 24 scheduler claims.
The caller keeps its pool within `with_pool` on the owning
coordinator and uses it for one batch at a time.
[Run a sequence of frames](../../GUIDE.md#can-a-checked-caller-reuse-my-pool).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | oneframe | prove | 7.855 / 7.939 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | oneframe | first build | 9.213 / 9.353 | 1.17 | 1.56 | 1.00 | 3.48 |
| Mac | oneframe | repeat, 1 worker | 1.608 / 1.640 | 0.21 | 0.31 | 0.30 | 1.38 |
| Mac | oneframe | repeat, 4 workers | 0.925 / 0.941 | 0.12 | 0.33 | 0.31 | 1.38 |
| Mac | oneframe | verify | 0.349 / 0.355 | 0.04 | 0.08 | 0.21 | 0.29 |
| Linux VM | oneframe | prove | 7.563 / 7.664 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | oneframe | first build | 8.764 / 8.855 | 1.16 | 1.34 | 1.00 | — |
| Linux VM | oneframe | repeat, 1 worker | 1.500 / 1.512 | 0.20 | 0.19 | 0.69 | — |
| Linux VM | oneframe | repeat, 4 workers | 0.830 / 0.837 | 0.11 | 0.20 | 0.69 | — |
| Linux VM | oneframe | verify | 0.312 / 0.315 | 0.04 | 0.04 | 0.19 | — |

Median proof time was 7.939 s on the Mac and 7.664 s
in the guest. Going from one to four workers on a
repeat build brought the medians from 1.640 to 0.941 s
and from 1.512 to 0.837 s. CPU use rose slightly. The
Mac instruction ratios agreed to two decimal places.
Checking the saved evidence took 0.355 and 0.315 s.

## A negative for every frame

[The driver](negatives.ml) supplies 262,144 valid pixels.
Every call must validate the entire input, produce the
negative and pass a comparison with the original
pixels inverted using an exclusive OR. The driver
constructs the input and expected result outside
the measurement.

- `oneframe` uses `Photos.fresh`, including domain
  startup and teardown in each accepted parallel call.
- `roll` uses `Photos.reuse`. One pool spans the timed
  calls. The separate allocation profile includes the
  pool and a single batch.

Both parallel workers request eight domains with
a grain of 256. The capacity varies between runs.
At capacity one the operation can run inline. The
direct driver always uses `Photos.direct`, which
validates the same input and uses a direct map.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | oneframe | direct | 2.570 / 2.643 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | oneframe | 1 | 2.714 / 2.782 | 0.95× | 1.05 | 14.2 | 2.000 | 1.13 |
| Mac | oneframe | 2 | 4.166 / 4.323 | 0.61× | 2.14 | 40.2 | 4.001 | 1.77 |
| Mac | oneframe | 4 | 3.695 / 3.854 | 0.69× | 2.42 | 39.5 | 4.002 | 1.75 |
| Mac | oneframe | 8 | 4.005 / 4.169 | 0.63× | 3.40 | 47.1 | 4.004 | 1.84 |
| Mac | roll | direct | 2.611 / 2.645 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | roll | 1 | 2.772 / 2.817 | 0.94× | 1.06 | 14.3 | 2.001 | 1.13 |
| Mac | roll | 2 | 3.778 / 4.084 | 0.65× | 2.01 | 36.7 | 4.002 | 1.70 |
| Mac | roll | 4 | 3.486 / 3.664 | 0.73× | 2.22 | 44.1 | 4.003 | 1.71 |
| Mac | roll | 8 | 3.733 / 3.923 | 0.68× | 2.92 | 52.8 | 4.006 | 1.81 |
| Linux VM | oneframe | direct | 2.588 / 2.624 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | oneframe | 1 | 2.734 / 2.783 | 0.95× | 1.05 | 16.4 | 2.000 | — |
| Linux VM | oneframe | 2 | 4.797 / 5.111 | 0.52× | 2.57 | 18.3 | 4.001 | — |
| Linux VM | oneframe | 4 | 5.838 / 6.116 | 0.43× | 4.35 | 20.9 | 4.002 | — |
| Linux VM | oneframe | 8 | 8.116 / 8.323 | 0.32× | 8.01 | 28.5 | 4.004 | — |
| Linux VM | roll | direct | 2.608 / 2.650 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | roll | 1 | 2.721 / 2.788 | 0.95× | 1.05 | 16.4 | 2.001 | — |
| Linux VM | roll | 2 | 4.042 / 4.131 | 0.65× | 2.03 | 26.6 | 4.002 | — |
| Linux VM | roll | 4 | 4.281 / 4.627 | 0.58× | 2.85 | 32.6 | 4.003 | — |
| Linux VM | roll | 8 | 6.088 / 6.334 | 0.42× | 4.70 | 31.8 | 4.006 | — |

At eight domains the reused pool won 11 of 12 pairs
on the Mac and all 12 in the guest. Median ratios of
fresh to reused time were 1.051 and 1.310. The two
direct controls used the same function. Their paired
ratios were 1.003 and 0.996.

The pool also reduced CPU time. Fresh workers used
1.15 times as much CPU as reused workers on the Mac
and 1.71 times as much in the guest. The Mac retired
only 0.8% more instructions with fresh workers. Median
peak memory rose with reuse, from 47.1 to 52.8 MiB
on the Mac and from 28.5 to 31.8 MiB in the guest.

A direct call allocated 2,097,176 bytes. At eight
domains the fresh version allocated 4,198,712 bytes.
Creating a pool and using it once took 4,200,640 bytes.
That last number includes startup even though the
timer for a sequence excludes it.

Validation and comparison each visit every pixel in
order. The parallel part has only a subtraction to
do per pixel. Reusing workers removes one expense
but leaves those scans and the extra storage. Four
domains gave the best parallel median on the Mac.
In the guest the fastest choice after direct was a
single inline worker.

## Reproduce

Read the individual observations.

- build-oneframe · [Mac](data/build-oneframe-mac.json) · [Linux](data/build-oneframe-linux.json)
- oneframe · [Mac](data/oneframe-mac.json) · [Linux](data/oneframe-linux.json)
- roll · [Mac](data/roll-mac.json) · [Linux](data/roll-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build oneframe --run oneframe roll
```

For fresh measurements, start at the root of the measured
commit, `91d718d2`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-oneframe.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-oneframe-$host.json" --program oneframe --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/oneframe-$host.json" --program oneframe \
  --pair roll "$out/roll-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
