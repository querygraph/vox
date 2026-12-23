# What does a precondition cost at the caller?

[The inbox](../../examples/inbox/) reads the first value of
every nonempty suffix of a list. [Its contract](../../GUIDE.md#when-is-a-call-allowed)
requires each of those lists to have a first element. Both
AnTT kernels check that it always does.

Both forms allocated exactly the same number of bytes on
each host at each capacity. A precondition on `first` creates
proof work at the caller. You can leave it in place without
adding a dynamic test to the native function.

## From source to a checked object

Measured [84abc8f3](https://github.com/querygraph/vox/commit/84abc8f317d5bb0c9cc23360b9feb4f1e67eb8f8)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The module includes a result condition, a checked Boolean,
two automatic proofs about calls and an authored equality.
It supplies both operations in the comparison.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | suffixes | prove | 7.593 / 7.899 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | suffixes | first build | 9.289 / 9.396 | 1.19 | 1.44 | 1.42 | 3.83 |
| Mac | suffixes | repeat, 1 worker | 1.852 / 1.935 | 0.25 | 0.23 | 0.48 | 1.55 |
| Mac | suffixes | repeat, 4 workers | 1.043 / 1.060 | 0.14 | 0.26 | 0.60 | 1.56 |
| Mac | suffixes | verify | 0.310 / 0.317 | 0.04 | 0.04 | 0.23 | 0.22 |
| Linux VM | suffixes | prove | 7.645 / 7.995 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | suffixes | first build | 9.889 / 10.088 | 1.27 | 1.35 | 1.07 | — |
| Linux VM | suffixes | repeat, 1 worker | 2.142 / 2.186 | 0.27 | 0.18 | 1.00 | — |
| Linux VM | suffixes | repeat, 4 workers | 1.365 / 1.408 | 0.18 | 0.20 | 1.00 | — |
| Linux VM | suffixes | verify | 0.287 / 0.303 | 0.04 | 0.02 | 0.27 | — |

A repeated build with four workers took a median 1.060 s
on the Mac and 1.408 s on Linux. It rechecks the identities
of the tools. An offline check of the saved result took
about 0.3 s. Only the first two rows on each system ask
both kernels to check the proof again. This comparison
includes the entire module and its law. It cannot isolate
the cost of a single proof obligation.

## Read the head or wrap each element

[The client](queues.ml) prepares lists of 256 consecutive
integers and checks every result against its input, in order.

- `suffixes` builds a nonempty list at each step and calls
  the operation that reads its head.
- `wrapped` calls the same module's higher-order map with
  the function that places an element in `Some`.

These operations are equal by the checked law. The native
compiler may eliminate intermediate values. The attribute
introduces no runtime tests.

Each batch assigns 1,024 inputs in chunks of eight. Aurox
0.4.0 supplies the reusable worker pool. The proof covers
the operations on a single input. The surrounding parallel
client and its checks are ordinary native code.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | suffixes | direct | 4.794 / 5.163 | 1.00× | 1.00 | 16.5 | 10.008 | 1.00 |
| Mac | suffixes | 1 | 5.196 / 5.391 | 0.96× | 1.04 | 16.5 | 10.008 | 0.99 |
| Mac | suffixes | 2 | 2.624 / 2.802 | 1.83× | 1.08 | 25.1 | 10.033 | 1.13 |
| Mac | suffixes | 4 | 1.505 / 1.553 | 3.32× | 1.16 | 40.3 | 10.034 | 1.27 |
| Mac | suffixes | 8 | 0.951 / 1.007 | 5.18× | 1.41 | 61.2 | 10.037 | 1.69 |
| Mac | wrapped | direct | 5.230 / 5.414 | 1.00× | 1.00 | 16.5 | 10.008 | 1.00 |
| Mac | wrapped | 1 | 5.438 / 5.588 | 0.97× | 1.03 | 16.5 | 10.008 | 0.99 |
| Mac | wrapped | 2 | 2.663 / 2.910 | 1.90× | 1.04 | 25.2 | 10.033 | 1.12 |
| Mac | wrapped | 4 | 1.589 / 1.643 | 3.31× | 1.16 | 40.6 | 10.034 | 1.29 |
| Mac | wrapped | 8 | 1.016 / 1.048 | 5.20× | 1.40 | 60.0 | 10.037 | 1.64 |
| Linux VM | suffixes | direct | 5.013 / 5.332 | 1.00× | 1.00 | 18.5 | 10.008 | — |
| Linux VM | suffixes | 1 | 4.921 / 5.196 | 1.01× | 0.99 | 18.5 | 10.008 | — |
| Linux VM | suffixes | 2 | 2.746 / 2.837 | 1.86× | 1.04 | 27.0 | 10.033 | — |
| Linux VM | suffixes | 4 | 2.300 / 2.681 | 2.05× | 1.31 | 39.1 | 10.034 | — |
| Linux VM | suffixes | 8 | 2.826 / 3.076 | 1.75× | 1.46 | 54.0 | 10.037 | — |
| Linux VM | wrapped | direct | 5.265 / 5.520 | 1.00× | 1.00 | 18.5 | 10.008 | — |
| Linux VM | wrapped | 1 | 5.189 / 5.514 | 0.99× | 1.01 | 18.6 | 10.008 | — |
| Linux VM | wrapped | 2 | 2.890 / 3.033 | 1.83× | 1.05 | 27.0 | 10.033 | — |
| Linux VM | wrapped | 4 | 2.496 / 2.725 | 2.03× | 1.30 | 39.8 | 10.034 | — |
| Linux VM | wrapped | 8 | 2.901 / 3.270 | 1.69× | 1.46 | 57.4 | 10.037 | — |

The direct clients each allocated 10,493,960 bytes for
262,144 messages. An extra list cell for each message would
have added 6 MiB. We saw no such difference.

Eight domains gave the shortest medians on the Mac, with
about five times the direct throughput. Reading the heads
won all twelve pairs there by a median of 4%. Four domains
gave the shortest medians in the guest, where each client
won six of the twelve pairs. The small difference on the
Mac gives us no reason to require either interface. Choose
the operation whose precondition best matches the caller.

## Reproduce

Read the individual observations.

- build-suffixes · [Mac](data/build-suffixes-mac.json) · [Linux](data/build-suffixes-linux.json)
- suffixes · [Mac](data/suffixes-mac.json) · [Linux](data/suffixes-linux.json)
- wrapped · [Mac](data/wrapped-mac.json) · [Linux](data/wrapped-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build suffixes --run suffixes wrapped
```

For fresh measurements, start at the root of the measured
commit, `84abc8f3`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-suffixes.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-suffixes-$host.json" --program suffixes --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/suffixes-$host.json" --program suffixes \
  --pair wrapped "$out/wrapped-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
