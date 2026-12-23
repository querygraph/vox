# The cost of a guarded reading

[The meter](../../examples/meter/dial.ml) gets an optional
machine integer. Use the [two deliberate overflows](../../GUIDE.md#can-the-test-itself-overflow)
to tell apart the check guarding an operation and the
operation itself.

For both operations every direct run beat its two, four
and eight domain partners. The 262,144 answers each need
a word. Gathering values or errors from parallel workers
allocated about three additional words per answer.

## From source to a checked object

Measured [75b36209](https://github.com/querygraph/vox/commit/75b362091144a40451bbf391fb9d29a26b458128)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Eight client claims cover the two contracts, scalar
safety and three workers. The 24 scheduler facts include
reusing the same pool after failure. Both kernels check
the proof. The generated model shares the default of
each guarded lookup. No hand proof is needed.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | ticks | prove | 10.759 / 11.028 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | ticks | first build | 12.057 / 12.478 | 1.14 | 1.29 | 1.43 | 3.57 |
| Mac | ticks | repeat, 1 worker | 2.005 / 2.057 | 0.19 | 0.17 | 0.74 | 1.44 |
| Mac | ticks | repeat, 4 workers | 1.089 / 1.106 | 0.10 | 0.18 | 0.74 | 1.44 |
| Mac | ticks | verify | 0.397 / 0.404 | 0.04 | 0.04 | 0.43 | 0.27 |
| Linux VM | ticks | prove | 11.480 / 11.852 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | ticks | first build | 13.791 / 14.044 | 1.19 | 1.23 | 1.00 | — |
| Linux VM | ticks | repeat, 1 worker | 2.077 / 2.118 | 0.18 | 0.13 | 1.00 | — |
| Linux VM | ticks | repeat, 4 workers | 1.288 / 1.391 | 0.12 | 0.13 | 1.00 | — |
| Linux VM | ticks | verify | 0.372 / 0.382 | 0.03 | 0.02 | 0.25 | — |

The contract for a scalar tick includes its exact result.
For the parallel lookup the proof checks that every call
of `cell` is allowed. The native driver also checks which
cell it got. Fresh proofs took a median 11.028 s on Mac
and 11.852 s in the guest. Reusing a checked build with
four workers took 1.106 s and 1.391 s. Offline verification
took 0.404 s and 0.382 s.

## One batch of 262,144 readings

[The driver](meters.ml) omits every fifth reading, starting
at zero. Among the remaining positions it sets every 127th
to the largest integer. The other readings permute multiples
of 1,171 modulo 65,536 before subtracting 8,192.

- `ticks` advances a counter. Missing readings give zero.
  Already full counters remain full.
- `fetch` treats each reading as a possible index into one
  shared table with 49,152 entries. Missing and out-of-range
  indices give −1. Every other element must equal its index
  with the low and fifth bits flipped.

Both workers request eight domains with a grain of 256.
The direct baseline for each uses `Iarray.init` to apply
the scalar operation. Both timings include checking every
answer. Execution uses a warm pool. Allocation includes
a pool lifetime and one batch.

The harness alternates the workloads at each domain count
in one executable. A speedup is relative to that operation's
own direct run.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | ticks | direct | 6.790 / 6.983 | 1.00× | 1.00 | 20.8 | 2.000 | 1.00 |
| Mac | ticks | 1 | 6.643 / 6.855 | 1.02× | 0.98 | 20.8 | 2.001 | 0.99 |
| Mac | ticks | 2 | 16.632 / 17.507 | 0.40× | 3.36 | 64.2 | 8.002 | 2.90 |
| Mac | ticks | 4 | 12.859 / 13.191 | 0.53× | 3.29 | 87.3 | 8.003 | 2.66 |
| Mac | ticks | 8 | 11.322 / 11.597 | 0.60× | 3.68 | 85.0 | 8.006 | 2.75 |
| Mac | fetch | direct | 7.846 / 8.075 | 1.00× | 1.00 | 20.8 | 2.000 | 1.00 |
| Mac | fetch | 1 | 7.924 / 8.163 | 0.99× | 1.01 | 20.8 | 2.001 | 0.98 |
| Mac | fetch | 2 | 17.872 / 18.894 | 0.43× | 3.18 | 70.2 | 8.002 | 2.77 |
| Mac | fetch | 4 | 13.693 / 14.038 | 0.58× | 3.11 | 88.4 | 8.003 | 2.55 |
| Mac | fetch | 8 | 11.925 / 12.419 | 0.65× | 3.46 | 89.2 | 8.006 | 2.66 |
| Linux VM | ticks | direct | 6.414 / 6.861 | 1.00× | 1.00 | 23.0 | 2.000 | — |
| Linux VM | ticks | 1 | 6.340 / 6.441 | 1.03× | 0.99 | 23.1 | 2.001 | — |
| Linux VM | ticks | 2 | 19.700 / 23.487 | 0.32× | 3.72 | 39.8 | 8.002 | — |
| Linux VM | ticks | 4 | 20.240 / 24.915 | 0.29× | 4.56 | 52.5 | 8.003 | — |
| Linux VM | ticks | 8 | 25.068 / 27.855 | 0.25× | 5.42 | 62.8 | 8.006 | — |
| Linux VM | fetch | direct | 7.557 / 8.024 | 1.00× | 1.00 | 23.0 | 2.000 | — |
| Linux VM | fetch | 1 | 7.644 / 7.806 | 1.03× | 0.97 | 23.0 | 2.001 | — |
| Linux VM | fetch | 2 | 22.572 / 25.967 | 0.31× | 3.30 | 40.0 | 8.002 | — |
| Linux VM | fetch | 4 | 23.763 / 26.793 | 0.32× | 3.80 | 53.0 | 8.003 | — |
| Linux VM | fetch | 8 | 26.083 / 30.014 | 0.27× | 4.74 | 62.6 | 8.006 | — |

Of the 262,144 readings, 52,429 are absent and 1,652 are
full. That leaves 208,063 increments. The other program
reads 156,045 entries and returns the fallback 106,099
times. It does more than a comparison and an addition.
That difference is clearest on the direct path. The
paired time ratio for ticks to fetch was 0.862 on Mac
and 0.822 in the guest.

Each direct batch allocated 2,097,240 bytes. At eight
domains the update allocated 8,394,840 bytes and the
lookup 24 more on each host. The [parallel implementation](../../lib/parallel.ml)
has an intermediate array with a slot per index and a
two-word `Ok` for every successful answer. That accounts
for 6 MiB beyond the final array. A coordinator reads the
results in order after the workers finish.

The direct loops won all 144 comparisons with multiple
domains. On Mac, eight domains used 3.68 and 3.46 times
the direct CPU time and 2.75 and 2.66 times the instructions
for the two jobs respectively. In the guest the CPU ratios
were 5.42 and 4.74. Changing the grain alone would still
leave one slot and one wrapper per answer. For this size
of operation we would use the inline path.

## Reproduce

Read the individual observations.

- build-ticks · [Mac](data/build-ticks-mac.json) · [Linux](data/build-ticks-linux.json)
- ticks · [Mac](data/ticks-mac.json) · [Linux](data/ticks-linux.json)
- fetch · [Mac](data/fetch-mac.json) · [Linux](data/fetch-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build ticks --run ticks fetch
```

For fresh measurements, start at the root of the measured
commit, `75b36209`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-ticks.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-ticks-$host.json" --program ticks --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/ticks-$host.json" --program ticks \
  --pair fetch "$out/fetch-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
