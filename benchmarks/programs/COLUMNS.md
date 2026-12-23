# What does it cost to keep two columns aligned?

[The columns program](../../examples/columns/) converts a list
of pairs into two lists. [The Guide](../../GUIDE.md#what-belongs-in-the-result)
checks both lengths and proves that the columns reconstruct the
input in order.

When a consumer can read the two columns together, rebuilding
the list costs 12 MiB per batch. We can establish that the
pairing survives without doing a round trip at run time.

## From source to a checked object

Measured [61e839ab](https://github.com/querygraph/vox/commit/61e839ab43c2d320c6d0e07775de532606862d97)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Vox proves a postcondition by induction on the input. The
handwritten law identifies the original rows under reconstruction.
Both claims and both operations are in the same compiled module.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | split | prove | 7.358 / 7.527 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | split | first build | 8.873 / 9.005 | 1.20 | 1.45 | 1.37 | 3.84 |
| Mac | split | repeat, 1 worker | 1.816 / 1.828 | 0.24 | 0.23 | 0.49 | 1.56 |
| Mac | split | repeat, 4 workers | 1.021 / 1.033 | 0.14 | 0.26 | 0.61 | 1.57 |
| Mac | split | verify | 0.290 / 0.295 | 0.04 | 0.04 | 0.23 | 0.22 |
| Linux VM | split | prove | 7.518 / 7.694 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | split | first build | 9.666 / 9.826 | 1.28 | 1.35 | 1.07 | — |
| Linux VM | split | repeat, 1 worker | 2.082 / 2.112 | 0.27 | 0.18 | 1.00 | — |
| Linux VM | split | repeat, 4 workers | 1.300 / 1.359 | 0.18 | 0.20 | 1.00 | — |
| Linux VM | split | verify | 0.277 / 0.282 | 0.04 | 0.02 | 0.27 | — |

The first proof took a median 7.527 s on the Mac and 7.694 s
in the guest. Reading an unchanged entry with four workers
took 1.033 s and 1.359 s respectively. Offline verification
took less than 0.3 s at the median on both systems. It checks
a local record without running either proof kernel again.

## Compare the columns or reconstruct the rows

[The client](tables.ml) creates lists of 256 pairs with repeated
keys. Each key is the global row index modulo seventeen.
The value is the index itself.

- `split` builds two lists and compares their entries with
  the input side by side.
- `join` makes the same two lists, then reconstructs the
  rows and compares the entire table with the input.

Both comparisons check the payload and order, including
duplicates. The latter builds an extra list of pairs.

Each batch assigns 1,024 inputs in chunks of eight. Aurox
0.4.0 supplies the reusable worker pool. The proof covers
the operations on a single input. The surrounding parallel
client and its checks are ordinary native code.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | split | direct | 9.054 / 9.281 | 1.00× | 1.00 | 22.6 | 18.008 | 1.00 |
| Mac | split | 1 | 8.998 / 9.323 | 0.99× | 1.01 | 22.6 | 18.008 | 1.00 |
| Mac | split | 2 | 4.756 / 4.878 | 1.91× | 1.04 | 31.3 | 18.033 | 1.06 |
| Mac | split | 4 | 2.564 / 2.634 | 3.54× | 1.10 | 47.7 | 18.034 | 1.16 |
| Mac | split | 8 | 1.605 / 1.642 | 5.65× | 1.32 | 76.2 | 18.037 | 1.39 |
| Mac | join | direct | 9.847 / 10.118 | 1.00× | 1.00 | 23.0 | 30.008 | 1.00 |
| Mac | join | 1 | 9.666 / 9.998 | 1.00× | 1.00 | 23.0 | 30.008 | 1.00 |
| Mac | join | 2 | 5.306 / 5.412 | 1.85× | 1.07 | 31.8 | 30.033 | 1.04 |
| Mac | join | 4 | 2.907 / 3.005 | 3.37× | 1.16 | 48.1 | 30.034 | 1.10 |
| Mac | join | 8 | 1.857 / 1.959 | 5.21× | 1.43 | 79.1 | 30.037 | 1.28 |
| Linux VM | split | direct | 9.272 / 9.732 | 1.00× | 1.00 | 24.6 | 18.008 | — |
| Linux VM | split | 1 | 9.526 / 9.883 | 0.98× | 1.02 | 24.7 | 18.008 | — |
| Linux VM | split | 2 | 5.230 / 5.386 | 1.79× | 1.09 | 33.3 | 18.033 | — |
| Linux VM | split | 4 | 3.473 / 4.315 | 2.26× | 1.21 | 48.5 | 18.034 | — |
| Linux VM | split | 8 | 4.491 / 5.126 | 1.98× | 1.49 | 73.9 | 18.037 | — |
| Linux VM | join | direct | 10.206 / 11.001 | 1.00× | 1.00 | 25.1 | 30.008 | — |
| Linux VM | join | 1 | 10.523 / 10.914 | 1.00× | 1.00 | 25.2 | 30.008 | — |
| Linux VM | join | 2 | 5.989 / 6.252 | 1.77× | 1.11 | 33.8 | 30.033 | — |
| Linux VM | join | 4 | 3.969 / 5.154 | 2.13× | 1.26 | 49.6 | 30.034 | — |
| Linux VM | join | 8 | 4.527 / 6.621 | 1.64× | 1.61 | 80.4 | 30.037 | — |

Reconstruction allocated 12,582,912 extra bytes at every
capacity on each host. Dividing by 262,144 gives 48 bytes per
row. The pair and the list cell each occupy three words. The
same difference is visible in the direct loop, which never
starts a pool.

The Mac finished the side-by-side comparison first in all
sixty paired rounds. At eight domains its median elapsed time
was 1.642 ms, against 1.959 ms with reconstruction. For both
clients the lower latency came with more total CPU time and
higher peak memory than the direct loop.

In the Linux guest, splitting alone won 58 of sixty pairs.
Four domains had the best median for both clients. At eight,
reconstruction times varied by a factor of two. Both clients
still beat their direct baselines in every round at two, four
and eight domains on both hosts. No single domain count was
best on both.

## Reproduce

Read the individual observations.

- build-split · [Mac](data/build-split-mac.json) · [Linux](data/build-split-linux.json)
- split · [Mac](data/split-mac.json) · [Linux](data/split-linux.json)
- join · [Mac](data/join-mac.json) · [Linux](data/join-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build split --run split join
```

For fresh measurements, start at the root of the measured
commit, `61e839ab`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-split.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-split-$host.json" --program split --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/split-$host.json" --program split \
  --pair join "$out/join-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
