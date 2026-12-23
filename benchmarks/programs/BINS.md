# Two reads of one record

[The warehouse example](../../examples/inventory/bins.ml)
takes one item from each unlocked bin whose count exceeds
its floor. Every worker receives the
whole immutable input. [Follow one pair of reads](../../GUIDE.md#do-two-reads-agree)
to see what a repeated observation gives the proof.

Only 98,300 of the 262,144 bins changed. We returned a full
array but the extra allocation over a Boolean array matched
just those 98,300 records at every capacity.

## From source to a checked object

Measured [a46a7cf3](https://github.com/querygraph/vox/commit/a46a7cf3000e29d7835433f775c5f396fb942b27)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Six generated claims and one independent law cover the
application. They include a proof about the fields at
indices learned to be equal after two reads. Both workers
share 24 scheduler claims.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | bins | prove | 8.484 / 9.510 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | bins | first build | 10.088 / 11.235 | 1.18 | 1.35 | 1.44 | 3.69 |
| Mac | bins | repeat, 1 worker | 1.853 / 2.050 | 0.22 | 0.18 | 0.51 | 1.48 |
| Mac | bins | repeat, 4 workers | 1.062 / 1.201 | 0.12 | 0.20 | 0.63 | 1.49 |
| Mac | bins | verify | 0.355 / 0.390 | 0.04 | 0.04 | 0.27 | 0.27 |
| Linux VM | bins | prove | 9.015 / 9.561 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | bins | first build | 11.456 / 12.060 | 1.26 | 1.30 | 1.08 | — |
| Linux VM | bins | repeat, 1 worker | 2.211 / 2.285 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | bins | repeat, 4 workers | 1.478 / 1.540 | 0.16 | 0.18 | 1.00 | — |
| Linux VM | bins | verify | 0.360 / 0.376 | 0.04 | 0.02 | 0.31 | — |

The proof accounts for both observations even if the
compiler later combines the reads. It took a median 9.510 s
on the Mac and 9.561 s in the guest. A four-worker rebuild
took 1.201 s and 1.540 s. The stored evidence verified in
0.390 s and 0.376 s.

## Pick items from 262,144 bins

[The benchmark](inventory.ml) uses four permutations of the
signed 16-bit range. The floor is zero and one quarter of
the bins are locked. Each call starts from the same original
array. It never consumes the result of a previous batch.

`bins` returns one bin at each position. Its caller checks
every field. `picks` checks the postcondition and publishes
the Boolean. Its caller checks that all are true. Both
request eight domains and a grain of 256. The final scan
counts in both timings. The Boolean worker reads its input
twice in the source. Its direct counterpart passes a single
read to both operations.

The direct version runs `Iarray.init` on the same element
operation. The pooled version calls the two checked exports.
We warm the pool before timing. For allocation we include
its full lifetime and one batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | bins | direct | 10.693 / 11.142 | 1.00× | 1.00 | 34.3 | 5.000 | 1.00 |
| Mac | bins | 1 | 10.704 / 11.110 | 1.01× | 0.99 | 34.3 | 5.001 | 0.99 |
| Mac | bins | 2 | 20.981 / 22.141 | 0.50× | 2.71 | 86.8 | 11.002 | 2.35 |
| Mac | bins | 4 | 14.991 / 16.223 | 0.70× | 2.62 | 93.0 | 11.003 | 2.24 |
| Mac | bins | 8 | 14.231 / 14.674 | 0.76× | 3.10 | 92.7 | 11.006 | 2.47 |
| Mac | picks | direct | 4.546 / 4.818 | 1.00× | 1.00 | 31.3 | 2.000 | 1.00 |
| Mac | picks | 1 | 4.514 / 4.837 | 0.97× | 1.03 | 31.3 | 2.001 | 0.99 |
| Mac | picks | 2 | 14.815 / 15.569 | 0.31× | 4.55 | 80.8 | 8.002 | 3.52 |
| Mac | picks | 4 | 10.931 / 11.513 | 0.42× | 4.56 | 91.9 | 8.003 | 3.41 |
| Mac | picks | 8 | 9.776 / 10.254 | 0.48× | 5.26 | 93.1 | 8.006 | 3.63 |
| Linux VM | bins | direct | 10.694 / 11.717 | 1.00× | 1.00 | 36.4 | 5.000 | — |
| Linux VM | bins | 1 | 11.101 / 11.602 | 1.00× | 1.00 | 36.5 | 5.001 | — |
| Linux VM | bins | 2 | 21.025 / 21.732 | 0.54× | 2.59 | 67.9 | 11.002 | — |
| Linux VM | bins | 4 | 16.880 / 17.428 | 0.67× | 2.73 | 62.3 | 11.003 | — |
| Linux VM | bins | 8 | 18.985 / 21.607 | 0.55× | 3.73 | 79.5 | 11.006 | — |
| Linux VM | picks | direct | 4.780 / 5.076 | 1.00× | 1.00 | 33.4 | 2.000 | — |
| Linux VM | picks | 1 | 4.737 / 5.131 | 1.00× | 1.01 | 33.5 | 2.001 | — |
| Linux VM | picks | 2 | 13.873 / 15.078 | 0.34× | 4.19 | 54.5 | 8.002 | — |
| Linux VM | picks | 4 | 11.829 / 12.820 | 0.41× | 4.56 | 57.1 | 8.003 | — |
| Linux VM | picks | 8 | 14.657 / 16.189 | 0.31× | 6.86 | 66.9 | 8.006 | — |

There are 131,068 positive counts and 32,768 of those bins
are locked. For the remaining 98,300 bins the new record
costs 32 bytes apiece. The difference in allocation on both
systems was exactly 3,145,600 bytes. A row that cannot
change can be shared by both snapshots.

In direct runs, returning and scanning the records took a
median 2.333 times as long as checking each pick on the Mac
and 2.345 times as long in the guest. At eight domains these
ratios were 1.432 and 1.313. The jobs return different
results and have different final scans. This experiment
cannot price a second read in isolation.

The direct loop won every pair at two or more domains for
each task. At eight domains returning records used 3.10
times as much CPU time on the Mac and 3.73 times in the
guest as direct execution. The Mac instruction ratio was
2.47. The cheap update leaves little work to distribute.

## Reproduce

Read the individual observations.

- build-bins · [Mac](data/build-bins-mac.json) · [Linux](data/build-bins-linux.json)
- bins · [Mac](data/bins-mac.json) · [Linux](data/bins-linux.json)
- picks · [Mac](data/picks-mac.json) · [Linux](data/picks-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build bins --run bins picks
```

For fresh measurements, start at the root of the measured
commit, `a46a7cf3`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-bins.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-bins-$host.json" --program bins --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/bins-$host.json" --program bins \
  --pair picks "$out/picks-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
