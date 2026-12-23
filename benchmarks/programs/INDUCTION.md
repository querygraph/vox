# Does the shape of an album matter?

[The album program](../../examples/album/) fills missing tiles.
Vox generates an induction proof that every tile is present.
A hand proof shows that the rendered contents and layout stay
the same. [Follow the two proofs](../../GUIDE.md#can-vox-do-induction-for-me).

The shape mattered little here. Increasing depth from
eight to 255 changed the median time at eight domains by
less than 0.05 ms on either host. The balanced tree ran
4.73 times as fast on eight domains as in a direct loop on
the Mac. The Linux guest measured 3.10 times.

## From source to a checked object

Measured [6e26b6ff](https://github.com/querygraph/vox/commit/6e26b6ff856a24cc9fcdb43ed7b1bcc6c11df850)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

One proof covers both shapes, every finite depth and every
element type. The proof cost here is for the module, independent
of the number of tiles processed by the executable. The proof
gives no bound on the native stack or available memory.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | album | prove | 5.425 / 5.716 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | album | first build | 6.691 / 6.943 | 1.23 | 1.45 | 1.37 | 3.87 |
| Mac | album | repeat, 1 worker | 1.657 / 1.774 | 0.31 | 0.23 | 0.46 | 1.56 |
| Mac | album | repeat, 4 workers | 0.906 / 0.946 | 0.17 | 0.26 | 0.56 | 1.58 |
| Mac | album | verify | 0.270 / 0.280 | 0.05 | 0.04 | 0.24 | 0.21 |
| Linux VM | album | prove | 5.300 / 5.351 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | album | first build | 7.285 / 7.378 | 1.37 | 1.49 | 1.07 | — |
| Linux VM | album | repeat, 1 worker | 1.859 / 1.876 | 0.35 | 0.22 | 1.00 | — |
| Linux VM | album | repeat, 4 workers | 1.244 / 1.250 | 0.23 | 0.28 | 1.00 | — |
| Linux VM | album | verify | 0.239 / 0.244 | 0.05 | 0.03 | 0.27 | — |

Reusing the proof with four workers took 0.946 seconds
on the Mac and 1.250 seconds on Linux. This includes the
check of the installed tools. An offline check against the
saved tool identity took 0.280 and 0.244 seconds. Neither
repeat reconstructs the induction in the kernels.

## Keep the leaves and change the depth

[The client](pages.ml) builds trees with 256 leaves apiece
and a gap at each multiple of five in the global sequence.
Fill with −1 and check the value and position of every tile
in a left-to-right traversal. Check the final index too.

- `album` splits every range of leaves in half. The depth is eight.
- `spine` takes one leaf on the left and puts all remaining
  leaves on the right. The depth is 255.

The shapes have the same number of leaves and internal nodes.
Construction happens before timing. Shape can affect recursive
calls, allocation behavior and memory locality in both the
transformation and the validator.

Each batch assigns 1,024 inputs in chunks of eight. Aurox
0.3.0 supplies the reusable worker pool. The proof covers
the operations on a single input. The surrounding parallel
client and its checks are ordinary native code.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | album | direct | 3.669 / 4.191 | 1.00× | 1.00 | 23.8 | 13.984 | 1.00 |
| Mac | album | 1 | 3.722 / 4.224 | 0.97× | 1.03 | 23.8 | 13.984 | 1.00 |
| Mac | album | 2 | 2.018 / 2.144 | 1.92× | 1.03 | 32.5 | 14.009 | 1.14 |
| Mac | album | 4 | 1.127 / 1.201 | 3.48× | 1.10 | 47.9 | 14.011 | 1.38 |
| Mac | album | 8 | 0.842 / 0.881 | 4.73× | 1.51 | 69.9 | 14.014 | 1.87 |
| Mac | spine | direct | 3.773 / 4.102 | 1.00× | 1.00 | 23.8 | 13.984 | 1.00 |
| Mac | spine | 1 | 3.686 / 4.052 | 1.03× | 0.97 | 23.8 | 13.984 | 1.00 |
| Mac | spine | 2 | 1.988 / 2.208 | 1.88× | 1.05 | 32.4 | 14.009 | 1.13 |
| Mac | spine | 4 | 1.144 / 1.212 | 3.38× | 1.13 | 47.9 | 14.011 | 1.37 |
| Mac | spine | 8 | 0.860 / 0.889 | 4.59× | 1.56 | 70.1 | 14.014 | 1.85 |
| Linux VM | album | direct | 4.791 / 5.199 | 1.00× | 1.00 | 25.9 | 13.984 | — |
| Linux VM | album | 1 | 4.614 / 5.093 | 1.05× | 0.95 | 25.9 | 13.984 | — |
| Linux VM | album | 2 | 2.675 / 2.914 | 1.77× | 1.09 | 34.5 | 14.009 | — |
| Linux VM | album | 4 | 1.682 / 1.790 | 2.87× | 1.21 | 49.5 | 14.011 | — |
| Linux VM | album | 8 | 1.593 / 1.656 | 3.10× | 1.62 | 69.0 | 14.014 | — |
| Linux VM | spine | direct | 4.666 / 5.059 | 1.00× | 1.00 | 26.0 | 13.984 | — |
| Linux VM | spine | 1 | 4.654 / 5.080 | 1.01× | 0.99 | 25.9 | 13.984 | — |
| Linux VM | spine | 2 | 2.785 / 2.879 | 1.74× | 1.10 | 34.4 | 14.009 | — |
| Linux VM | spine | 4 | 1.721 / 1.815 | 2.65× | 1.32 | 49.6 | 14.011 | — |
| Linux VM | spine | 8 | 1.617 / 1.701 | 2.91× | 1.71 | 69.4 | 14.014 | — |

Two, four and eight domains each beat the direct loop in
every round on both hosts for both layouts. For the spines,
eight domains used 1.56 times the CPU time on Mac and 1.71
times on Linux. In the guest the last four domains saved
only 0.114 ms on the median spine run.

The two shapes allocated exactly the same number of bytes per
batch at every capacity. At eight domains the counter read
14,694,376 bytes, 30,688 more than in the direct loop.
Peak resident memory is different from the allocation
counter. It reached about 70 MiB at eight domains compared
with 24 to 26 MiB in the direct loop.

This comparison schedules whole albums. The recursive
operations inside one album still run sequentially.
A single spine with hundreds of thousands of leaves would
test a different limit.

## Reproduce

Read the individual observations.

- build-album · [Mac](data/build-album-mac.json) · [Linux](data/build-album-linux.json)
- album · [Mac](data/album-mac.json) · [Linux](data/album-linux.json)
- spine · [Mac](data/spine-mac.json) · [Linux](data/spine-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build album --run album spine
```

For fresh measurements, start at the root of the measured
commit, `6e26b6ff`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-album.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-album-$host.json" --program album --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/album-$host.json" --program album \
  --pair spine "$out/spine-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
