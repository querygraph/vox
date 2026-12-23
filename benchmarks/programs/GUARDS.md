# When can a scan stop early?

The [shift module](../../examples/shift/) asks for the first job
that can run. One program collects every eligible job and
takes the first element. The other returns as soon as the
first job passes its release check. AnTT checks that both
give exactly the same result.

Stopping early won all 120 pairs across both systems and
all five execution modes. The full search had a larger
parallel speedup on Mac. It still took over three times
as long as the early exit at eight domains.

## From the compiler to the proof

Measured [007bd797](https://github.com/querygraph/vox/commit/007bd79730de85305a35f6daa2aa5a9cd54223a6)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The generated proofs check a precondition and a Boolean
property. The two hand laws give a specification for
the returned ticket and an induction on the queue.
In the `Vacant` case, the precondition proof fails if
the function asks for a release status. Both programs
must handle an empty queue and a queue of blocked jobs.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | scan | prove | 8.955 / 9.190 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | scan | first build | 10.233 / 10.633 | 1.16 | 1.35 | 1.30 | 3.67 |
| Mac | scan | repeat, 1 worker | 1.978 / 2.103 | 0.23 | 0.22 | 0.70 | 1.50 |
| Mac | scan | repeat, 4 workers | 1.079 / 1.111 | 0.12 | 0.22 | 0.74 | 1.51 |
| Mac | scan | verify | 0.348 / 0.365 | 0.04 | 0.04 | 0.32 | 0.24 |
| Linux VM | scan | prove | 9.746 / 10.774 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | scan | first build | 12.131 / 13.072 | 1.24 | 1.27 | 1.00 | — |
| Linux VM | scan | repeat, 1 worker | 2.102 / 2.400 | 0.22 | 0.16 | 1.00 | — |
| Linux VM | scan | repeat, 4 workers | 1.331 / 1.578 | 0.15 | 0.16 | 1.00 | — |
| Linux VM | scan | verify | 0.342 / 0.391 | 0.04 | 0.03 | 0.20 | — |

The number of queues in the benchmark has no bearing on
the induction. Proving from scratch took a median 9.190 s
on Mac and 10.774 s in the guest. Four-worker rebuilds
took 1.111 s and 1.578 s. Checking the saved evidence
offline took 0.365 s and 0.391 s.

## A mixture of early, late and absent matches

The [native driver](shifts.ml) constructs 1,024 queues of
256 slots. Each eighth queue has no matches. For other
queues the first released ticket lies at the queue index
modulo 128. Tickets have distinct identifiers. The driver
checks both the expected presence and the exact identifier
on every run.

- `scan` stops at the first match.
- `collect` makes a list of matches before taking its head.

The input is identical. Both traversals use the same
checked module. Their unverified client runs batches with
the Aurox 0.5.0 pool in groups of eight queues. Time the
two traversals in alternating order. Speed compares a
traversal to its own direct run.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | scan | direct | 0.488 / 0.553 | 1.00× | 1.00 | 21.2 | 0.021 | 1.00 |
| Mac | scan | 1 | 0.517 / 0.537 | 1.01× | 0.99 | 21.2 | 0.021 | 1.00 |
| Mac | scan | 2 | 0.297 / 0.320 | 1.71× | 1.11 | 22.3 | 0.046 | 1.52 |
| Mac | scan | 4 | 0.188 / 0.194 | 2.84× | 1.20 | 22.7 | 0.048 | 2.15 |
| Mac | scan | 8 | 0.138 / 0.145 | 3.82× | 1.37 | 23.4 | 0.051 | 3.56 |
| Mac | collect | direct | 2.579 / 2.748 | 1.00× | 1.00 | 21.2 | 3.171 | 1.00 |
| Mac | collect | 1 | 2.575 / 2.802 | 1.00× | 1.00 | 21.2 | 3.171 | 1.00 |
| Mac | collect | 2 | 1.354 / 1.436 | 1.89× | 1.04 | 29.3 | 3.196 | 1.31 |
| Mac | collect | 4 | 0.777 / 0.829 | 3.36× | 1.11 | 40.1 | 3.198 | 1.89 |
| Mac | collect | 8 | 0.492 / 0.519 | 5.22× | 1.29 | 47.7 | 3.201 | 3.05 |
| Linux VM | scan | direct | 0.770 / 1.034 | 1.00× | 1.00 | 23.2 | 0.021 | — |
| Linux VM | scan | 1 | 0.750 / 0.903 | 1.03× | 0.97 | 23.3 | 0.021 | — |
| Linux VM | scan | 2 | 0.867 / 1.018 | 0.92× | 1.20 | 24.1 | 0.046 | — |
| Linux VM | scan | 4 | 0.683 / 1.236 | 0.84× | 1.21 | 24.4 | 0.048 | — |
| Linux VM | scan | 8 | 1.083 / 1.612 | 0.67× | 1.71 | 24.9 | 0.051 | — |
| Linux VM | collect | direct | 3.708 / 4.317 | 1.00× | 1.00 | 23.4 | 3.171 | — |
| Linux VM | collect | 1 | 3.821 / 4.355 | 0.95× | 1.02 | 23.2 | 3.171 | — |
| Linux VM | collect | 2 | 3.251 / 4.080 | 1.12× | 1.17 | 30.8 | 3.196 | — |
| Linux VM | collect | 4 | 2.574 / 3.968 | 1.06× | 1.35 | 40.0 | 3.198 | — |
| Linux VM | collect | 8 | 4.295 / 4.963 | 0.83× | 1.54 | 46.2 | 3.201 | — |

For this input the early exit examines 91,008 of 262,144
slots. The full traversal finds 137,624 eligible tickets.
Each needs a three-word list cell. The measured difference
was exactly 137,624 × 24 = 3,302,976 bytes per batch on
both machines at every capacity.

On Mac, the direct search took 0.553 ms. Eight domains
brought it down to 0.145 ms at 1.37 times the CPU time
and 3.56 times the instructions. Collecting all matches
went from 2.748 to 0.519 ms at 1.29 times the CPU time.
The extra work gave the pool more to distribute. The
paired speedups were 3.82× and 5.22× respectively.
At eight domains the early exit took a median 28.1% of
the time to collect all matches in the same round.

In the busy Linux guest that fraction was 31.5%. At
eight domains the two jobs cost 1.71 and 1.54 times
their own direct CPU time. The early exit lost eleven
of twelve rounds to its own direct loop. The full search
lost ten. The best choice for these queues in the guest
was to stop early and avoid splitting the work.

## Reproduce

Read the individual observations.

- build-scan · [Mac](data/build-scan-mac.json) · [Linux](data/build-scan-linux.json)
- scan · [Mac](data/scan-mac.json) · [Linux](data/scan-linux.json)
- collect · [Mac](data/collect-mac.json) · [Linux](data/collect-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build scan --run scan collect
```

For fresh measurements, start at the root of the measured
commit, `007bd797`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-scan.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-scan-$host.json" --program scan --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/scan-$host.json" --program scan \
  --pair collect "$out/collect-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
