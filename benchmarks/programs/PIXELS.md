# The cost of reading a color channel

[The RGB decoder](../../examples/pixels/rgb.ml) selects the
blue component of a pixel in a row. Read about [its two
different calculations](../../GUIDE.md#which-channel-did-we-read)
for the same offset. Only one uses a multiplication.

A correct offset can name a missing byte. In this row both
requests for pixel 65,535 got a positive check on the offset
and an absent result on the read. Fetching the bytes cost
about 2 MiB more than checking the offsets.

## From source to a checked object

Measured [1e8fc864](https://github.com/querygraph/vox/commit/1e8fc864650eaa3ae1282df18dd9d55cddaa131d)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The proof includes signed arithmetic, the postcondition for
the offset and the safety of the array reads. Both kernels
check seven application claims and 24 shared scheduler claims.
No companion file is needed.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | pixels | prove | 9.833 / 10.023 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | pixels | first build | 11.738 / 11.888 | 1.19 | 1.37 | 1.40 | 3.67 |
| Mac | pixels | repeat, 1 worker | 1.979 / 2.018 | 0.20 | 0.18 | 0.48 | 1.46 |
| Mac | pixels | repeat, 4 workers | 1.153 / 1.188 | 0.12 | 0.20 | 0.61 | 1.47 |
| Mac | pixels | verify | 0.414 / 0.426 | 0.04 | 0.04 | 0.27 | 0.29 |
| Linux VM | pixels | prove | 9.749 / 9.989 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | pixels | first build | 12.489 / 12.614 | 1.27 | 1.32 | 1.00 | — |
| Linux VM | pixels | repeat, 1 worker | 2.223 / 2.264 | 0.23 | 0.14 | 0.58 | — |
| Linux VM | pixels | repeat, 4 workers | 1.550 / 1.586 | 0.16 | 0.17 | 0.58 | — |
| Linux VM | pixels | verify | 0.421 / 0.426 | 0.04 | 0.03 | 0.18 | — |

The proof of the offset compares a product with a sum.
The proof of the read uses a separate bound on the length
of the supplied row. Checking the module from scratch took
a median 10.023 s on the Mac and 9.989 s in the guest.
With four workers a repeat build took 1.188 s and 1.586 s.
Offline verification took 0.426 s on both systems.

## Send 262,144 requests to the same row

[The benchmark](pixels.ml) requests a permutation of 131,072
indices twice. The smallest is −16,384. Half are outside the
16-bit range. The last pixel in the valid range lacks a blue
component. Every request receives an answer, including the
requests for that final pixel.

- `pixels` calls `gather`. The caller checks that each present
  answer is the byte in the original row and each absent
  answer is due to a bad index or an incomplete pixel.
- `offsets` calls `audit`. Its Boolean result checks the position
  for every request, independent of the bytes in the row.
  Pixel 65,535 has a correct offset even in a truncated row.

Both workers request eight domains with a grain of 256.
The direct version uses `Iarray.init` with the same operation
on one pixel. Both timings include the final scan. The pool
is warm when timing starts. Allocation includes its lifetime
and one batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | pixels | direct | 8.546 / 9.149 | 1.00× | 1.00 | 16.8 | 4.000 | 1.00 |
| Mac | pixels | 1 | 8.231 / 8.804 | 1.04× | 0.96 | 16.8 | 4.001 | 0.99 |
| Mac | pixels | 2 | 18.867 / 20.094 | 0.45× | 3.04 | 78.1 | 10.002 | 2.91 |
| Mac | pixels | 4 | 12.392 / 13.092 | 0.70× | 2.80 | 71.1 | 10.003 | 2.58 |
| Mac | pixels | 8 | 11.186 / 11.500 | 0.79× | 3.22 | 73.9 | 10.006 | 2.65 |
| Mac | offsets | direct | 3.153 / 3.342 | 1.00× | 1.00 | 11.8 | 2.000 | 1.00 |
| Mac | offsets | 1 | 3.176 / 3.234 | 1.03× | 0.97 | 11.8 | 2.001 | 0.99 |
| Mac | offsets | 2 | 11.960 / 13.068 | 0.26× | 5.61 | 63.2 | 8.002 | 4.78 |
| Mac | offsets | 4 | 8.594 / 8.978 | 0.37× | 5.62 | 76.6 | 8.003 | 4.35 |
| Mac | offsets | 8 | 7.527 / 8.086 | 0.42× | 6.45 | 78.9 | 8.006 | 4.47 |
| Linux VM | pixels | direct | 8.190 / 8.526 | 1.00× | 1.00 | 19.0 | 4.000 | — |
| Linux VM | pixels | 1 | 8.039 / 8.495 | 1.01× | 0.99 | 19.0 | 4.001 | — |
| Linux VM | pixels | 2 | 19.684 / 20.072 | 0.42× | 3.39 | 46.0 | 10.002 | — |
| Linux VM | pixels | 4 | 15.134 / 15.700 | 0.54× | 3.62 | 48.8 | 10.003 | — |
| Linux VM | pixels | 8 | 18.624 / 19.832 | 0.43× | 5.07 | 66.6 | 10.006 | — |
| Linux VM | offsets | direct | 3.198 / 3.348 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | offsets | 1 | 3.161 / 3.272 | 1.01× | 0.98 | 12.4 | 2.001 | — |
| Linux VM | offsets | 2 | 12.052 / 12.735 | 0.26× | 5.46 | 36.5 | 8.002 | — |
| Linux VM | offsets | 4 | 9.277 / 9.904 | 0.34× | 5.86 | 46.4 | 8.003 | — |
| Linux VM | offsets | 8 | 12.478 / 13.951 | 0.23× | 9.26 | 59.3 | 8.006 | — |

Of 131,072 requests for valid pixel numbers, 131,070 reached
a byte. Each successful read publishes a `Some` value with
a header and an integer. At 16 bytes each these values
account for all but 48 bytes of the extra allocation in
the direct loop. Missing values can all share `None`.

Fetching and checking the answers directly took a median
2.745 times as long as checking offsets on the Mac and
2.573 times in the guest. This includes a second lookup
by the caller for every present answer.

Eight domains brought the ratios down to 1.427 and 1.430,
but neither job beat its own direct time in any multidomain
pair. At eight domains, gathering used 3.22 times as much
CPU time on the Mac and 5.07 times as much in the guest as
its direct loop. The Mac instruction ratio was 2.65.

## Reproduce

Read the individual observations.

- build-pixels · [Mac](data/build-pixels-mac.json) · [Linux](data/build-pixels-linux.json)
- pixels · [Mac](data/pixels-mac.json) · [Linux](data/pixels-linux.json)
- offsets · [Mac](data/offsets-mac.json) · [Linux](data/offsets-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build pixels --run pixels offsets
```

For fresh measurements, start at the root of the measured
commit, `1e8fc864`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-pixels.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-pixels-$host.json" --program pixels --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/pixels-$host.json" --program pixels \
  --pair offsets "$out/offsets-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
