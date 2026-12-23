# What does it cost to return a new record?

[Give a new account its first reservation](../../examples/quotas/quota.ml)
if the limit permits one. The result includes every field of
the new account. [Build the example](../../GUIDE.md#what-should-a-reservation-change)
to see how the caller can check both a successful reservation
and a refusal.

Use the result you need. If you are checking just the
decision, each worker can do that locally. Keeping 262,144
accounts cost exactly 8 MiB more than returning the checks
at every capacity on both systems.

## From source to a checked object

Measured [7f728158](https://github.com/querygraph/vox/commit/7f728158e75aab9cce29fe00a37a47fa76588830)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The nine application claims include a check on the arithmetic
in the postcondition, a proof that the result satisfies it
and an independent law protecting paused accounts. The two
pooled workers share 24 scheduler claims.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | quotas | prove | 8.623 / 8.765 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | quotas | first build | 10.110 / 10.395 | 1.18 | 1.34 | 1.34 | 3.70 |
| Mac | quotas | repeat, 1 worker | 1.840 / 1.892 | 0.22 | 0.18 | 0.48 | 1.49 |
| Mac | quotas | repeat, 4 workers | 1.051 / 1.065 | 0.12 | 0.20 | 0.62 | 1.49 |
| Mac | quotas | verify | 0.348 / 0.362 | 0.04 | 0.04 | 0.27 | 0.27 |
| Linux VM | quotas | prove | 8.202 / 8.625 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | quotas | first build | 10.503 / 10.762 | 1.27 | 1.34 | 1.08 | — |
| Linux VM | quotas | repeat, 1 worker | 1.978 / 2.073 | 0.25 | 0.15 | 1.00 | — |
| Linux VM | quotas | repeat, 4 workers | 1.387 / 1.449 | 0.17 | 0.19 | 1.00 | — |
| Linux VM | quotas | verify | 0.320 / 0.340 | 0.04 | 0.02 | 0.31 | — |

Vox checks the reservation and its postcondition, including
both additions to the used count. Fresh proofs took a median
8.765 s on the Mac and 8.625 s in the guest. Rebuilding with
four workers took 1.065 s and 1.449 s. Offline verification
took 0.362 s and 0.340 s. Both workers use the same code
for a first reservation.

## A record or a Boolean at each of 262,144 positions

[The benchmark](quotas.ml) supplies four copies of every
signed 16-bit limit in a permuted order. With a positive
limit we can reserve one slot. With a nonpositive limit the
used count stays at zero. `quotas` returns the records for
the caller to check field by field. `openings` checks the
decision at each position and publishes one Boolean for
the caller to inspect. Both request eight domains and a
grain of 256. The final scan counts in both timings.

The direct version runs `Iarray.init` on the same element
operation. The pooled version calls the two checked exports.
We warm the pool before timing. For allocation we include
its full lifetime and one batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | quotas | direct | 13.533 / 15.026 | 1.00× | 1.00 | 24.3 | 10.000 | 1.00 |
| Mac | quotas | 1 | 13.842 / 14.401 | 1.03× | 0.97 | 21.3 | 10.001 | 0.98 |
| Mac | quotas | 2 | 20.068 / 21.233 | 0.70× | 2.18 | 89.4 | 16.002 | 1.78 |
| Mac | quotas | 4 | 11.612 / 17.067 | 0.90× | 2.29 | 98.4 | 16.003 | 1.83 |
| Mac | quotas | 8 | 14.641 / 15.952 | 0.95× | 2.96 | 97.4 | 16.006 | 1.87 |
| Mac | openings | direct | 2.450 / 2.635 | 1.00× | 1.00 | 10.3 | 2.000 | 1.00 |
| Mac | openings | 1 | 2.409 / 2.577 | 1.02× | 0.98 | 10.3 | 2.001 | 0.97 |
| Mac | openings | 2 | 11.145 / 12.234 | 0.21× | 6.56 | 67.8 | 8.002 | 5.61 |
| Mac | openings | 4 | 7.775 / 8.508 | 0.31× | 6.63 | 76.1 | 8.003 | 5.02 |
| Mac | openings | 8 | 7.300 / 7.943 | 0.33× | 7.92 | 77.5 | 8.006 | 5.17 |
| Linux VM | quotas | direct | 13.716 / 14.429 | 1.00× | 1.00 | 23.4 | 10.000 | — |
| Linux VM | quotas | 1 | 13.685 / 14.296 | 1.00× | 1.00 | 23.5 | 10.001 | — |
| Linux VM | quotas | 2 | 20.565 / 21.619 | 0.67× | 2.33 | 63.9 | 16.002 | — |
| Linux VM | quotas | 4 | 19.833 / 20.722 | 0.72× | 2.96 | 70.0 | 16.003 | — |
| Linux VM | quotas | 8 | 21.036 / 22.693 | 0.64× | 4.09 | 81.8 | 16.006 | — |
| Linux VM | openings | direct | 2.820 / 2.913 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | openings | 1 | 2.543 / 2.823 | 1.06× | 0.94 | 12.4 | 2.001 | — |
| Linux VM | openings | 2 | 11.262 / 12.436 | 0.24× | 5.99 | 36.5 | 8.002 | — |
| Linux VM | openings | 4 | 9.110 / 9.457 | 0.31× | 6.57 | 43.1 | 8.003 | — |
| Linux VM | openings | 8 | 10.809 / 12.591 | 0.25× | 9.95 | 46.1 | 8.006 | — |

Each account has a header and three fields. At 32 bytes
apiece, 262,144 accounts explain the entire difference in
allocation. Even though opening an account and reserving a
slot are separate operations, there is room for only one
record per result in the direct allocation. The Boolean
version has room for just the answer array and a few words.

Compare the full jobs, including their different final scans.
The median ratio of the direct times for records over checks
was 5.600 on the Mac and 4.872 in the guest. At eight domains
the ratios narrowed to 1.979 and 1.848. The scheduling work
is a large part of the cheaper job.

Returning records on eight domains beat the direct loop in
two of twelve Mac rounds, with median speed 0.95× and CPU
time 2.96 times as high. In the guest it won no rounds and
used 4.09 times as much CPU time. For these inputs, a single
domain is a good choice for both jobs.

## Reproduce

Read the individual observations.

- build-quotas · [Mac](data/build-quotas-mac.json) · [Linux](data/build-quotas-linux.json)
- quotas · [Mac](data/quotas-mac.json) · [Linux](data/quotas-linux.json)
- openings · [Mac](data/openings-mac.json) · [Linux](data/openings-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build quotas --run quotas openings
```

For fresh measurements, start at the root of the measured
commit, `7f728158`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-quotas.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-quotas-$host.json" --program quotas --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/quotas-$host.json" --program quotas \
  --pair openings "$out/openings-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
