# How much does a pixel cost?

[Rows](../../examples/rows/rows.ml) numbers the rows of an
image, then uses the same rule to select a color. The
[exercise](../../GUIDE.md#which-row-contains-this-pixel) follows
the result specification from Rattle's parallel chunks example
with an immutable representation.

A single division per pixel left little work to distribute.
The direct loops beat both programs at two, four and eight
domains in all 144 comparisons across Mac and Linux.

## From source to a checked object

Measured [13962a9d](https://github.com/querygraph/vox/commit/13962a9d9edd867109c2ee00d253d52f8514b6a4)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Five client claims cover the width test, the predicates and
two workers. Another 24 cover scheduling. The kernels check that
every reached division has a positive divisor. The exact result
condition uses the returned number or color at each position.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | lines | prove | 8.745 / 9.100 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | lines | first build | 10.374 / 10.419 | 1.15 | 1.29 | 1.38 | 3.58 |
| Mac | lines | repeat, 1 worker | 1.773 / 1.800 | 0.20 | 0.17 | 0.72 | 1.45 |
| Mac | lines | repeat, 4 workers | 0.986 / 0.999 | 0.11 | 0.18 | 0.74 | 1.45 |
| Mac | lines | verify | 0.354 / 0.358 | 0.04 | 0.04 | 0.39 | 0.26 |
| Linux VM | lines | prove | 9.268 / 9.479 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | lines | first build | 11.049 / 11.186 | 1.17 | 1.23 | 1.00 | — |
| Linux VM | lines | repeat, 1 worker | 1.896 / 1.911 | 0.20 | 0.13 | 1.00 | — |
| Linux VM | lines | repeat, 4 workers | 1.107 / 1.131 | 0.12 | 0.13 | 1.00 | — |
| Linux VM | lines | verify | 0.317 / 0.333 | 0.03 | 0.02 | 0.23 | — |

Each proof covers every admissible image and positive width.
Use the same proof when those inputs change. On Mac a fresh proof took a median 9.100 s.
An unchanged build with four workers took 0.999 s. The same
two commands took 9.479 s and 1.131 s in the guest. Offline
checks took 0.358 s and 0.333 s.

## A short last row

[The driver](images.ml) supplies width 641 at run time. Its
262,144 pixels give 408 full rows and 616 pixels in the last
one. A reference loop increments the column and carries into
the row. It never divides. It fills an expected array before
the clock starts.

- `lines` returns the row number, with fresh workers for each batch.
- `paint` uses the row as a color index. Its pool stays active.
  The color at index `i` is 32,767 minus `i`.

Both request eight domains with a grain of 256. Each comparison
runs the corresponding direct `Iarray.init` computation. All
versions check every answer during timing. The allocation
measurement includes the lifetime of a single batch. These
are different workloads. Compare each one with its own baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | lines | direct | 4.696 / 4.807 | 1.00× | 1.00 | 10.2 | 2.000 | 1.00 |
| Mac | lines | 1 | 4.828 / 5.055 | 0.96× | 1.04 | 12.3 | 2.000 | 1.13 |
| Mac | lines | 2 | 13.038 / 13.538 | 0.36× | 4.13 | 53.4 | 8.001 | 6.05 |
| Mac | lines | 4 | 10.583 / 10.846 | 0.45× | 4.58 | 66.3 | 8.002 | 5.85 |
| Mac | lines | 8 | 9.741 / 9.969 | 0.48× | 5.44 | 67.3 | 8.004 | 5.97 |
| Mac | paint | direct | 4.775 / 4.906 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | paint | 1 | 4.806 / 4.899 | 1.00× | 1.00 | 14.3 | 2.001 | 1.12 |
| Mac | paint | 2 | 11.904 / 13.280 | 0.37× | 3.88 | 63.8 | 8.002 | 5.68 |
| Mac | paint | 4 | 8.553 / 8.931 | 0.55× | 3.86 | 82.0 | 8.003 | 5.14 |
| Mac | paint | 8 | 7.710 / 8.111 | 0.60× | 4.63 | 82.6 | 8.006 | 5.25 |
| Linux VM | lines | direct | 4.751 / 4.945 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | lines | 1 | 4.685 / 4.814 | 1.03× | 0.97 | 12.4 | 2.000 | — |
| Linux VM | lines | 2 | 13.508 / 14.587 | 0.34× | 4.29 | 28.0 | 8.001 | — |
| Linux VM | lines | 4 | 15.061 / 16.591 | 0.30× | 5.29 | 28.0 | 8.002 | — |
| Linux VM | lines | 8 | 18.418 / 19.945 | 0.25× | 6.30 | 32.4 | 8.004 | — |
| Linux VM | paint | direct | 4.715 / 4.923 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | paint | 1 | 5.336 / 5.506 | 0.89× | 1.13 | 16.4 | 2.001 | — |
| Linux VM | paint | 2 | 13.038 / 13.775 | 0.35× | 4.11 | 38.6 | 8.002 | — |
| Linux VM | paint | 4 | 13.481 / 15.274 | 0.32× | 5.28 | 52.7 | 8.003 | — |
| Linux VM | paint | 8 | 15.286 / 16.637 | 0.29× | 6.51 | 65.2 | 8.006 | — |

Numbering took 4.807 ms directly and 9.969 ms at eight
domains on Mac. The latter cost 5.44 times the CPU time and
5.97 times the instructions of the direct loop. For painting,
the times were 4.906 and 8.111 ms and the ratios 4.63 and
5.25. The median direct times in the guest were 4.945 and
4.923 ms. At eight domains the CPU ratios there were 6.30
and 6.51.

Painting finished before numbering in all 24 pairs at
eight domains, even with the extra read. Painting also
reuses its workers. To isolate the effect of reuse, see
[the counter panel](PANEL.md), where the operation stays
the same.

The direct paths allocated about 2 MiB and the parallel
paths about 8 MiB. As in [the meter](METER.md), the latter
pay for intermediate results at every position. We would
use a direct loop for both tasks on these machines. The
[queue search](GUARDS.md) gives each worker a longer piece
of work and produces fewer results.

These timings are for the two OxCaml implementations. The
[Rattle program](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/examples/chunks/src/lib.rt#L54-L64)
fills disjoint mutable slices in place. The Vox program
constructs a fresh immutable array. We compare their
row-number rules on shared inputs. We did not run a
cross-language speed test.

## Reproduce

Read the individual observations.

- build-lines · [Mac](data/build-lines-mac.json) · [Linux](data/build-lines-linux.json)
- lines · [Mac](data/lines-mac.json) · [Linux](data/lines-linux.json)
- paint · [Mac](data/paint-mac.json) · [Linux](data/paint-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build lines --run lines paint
```

For fresh measurements, start at the root of the measured
commit, `13962a9d`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-lines.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-lines-$host.json" --program lines --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/lines-$host.json" --program lines \
  --pair paint "$out/paint-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
