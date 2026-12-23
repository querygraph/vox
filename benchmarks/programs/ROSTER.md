# Can the parallel client reuse the badge library?

The [worker](../../examples/teams/roster.ml) calls the
[original implementation](../../examples/records/badge.ml).
[Follow the proof](../../GUIDE.md#how-does-a-worker-use-another-library)
from one team to every position.

Yes. One compiled library served both workers. At two, four
and eight domains, each beat its own direct loop in every
round on both systems. Eight domains gave the best median
times on the Mac. Four is a good choice in the guest.

## From source to a checked object

Measured [2c2931a5](https://github.com/querygraph/vox/commit/2c2931a528706cf43ceb935cb5d47c81cc8f7a26)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

OxCaml compiles both units. The check includes
seven claims from the provider, three from the worker module
and 24 from the scheduler. The caller uses an existing proof
on lists in the provider's companion.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | freeze | prove | 9.637 / 11.135 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | freeze | first build | 11.413 / 13.215 | 1.18 | 1.34 | 1.46 | 3.21 |
| Mac | freeze | repeat, 1 worker | 1.902 / 2.194 | 0.20 | 0.17 | 0.57 | 1.20 |
| Mac | freeze | repeat, 4 workers | 1.074 / 1.254 | 0.11 | 0.18 | 0.69 | 1.21 |
| Mac | freeze | verify | 0.356 / 0.407 | 0.04 | 0.03 | 0.29 | 0.20 |
| Linux VM | freeze | prove | 9.369 / 9.638 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | freeze | first build | 11.577 / 11.736 | 1.22 | 1.30 | 1.08 | — |
| Linux VM | freeze | repeat, 1 worker | 2.066 / 2.074 | 0.22 | 0.14 | 1.00 | — |
| Linux VM | freeze | repeat, 4 workers | 1.405 / 1.434 | 0.15 | 0.18 | 1.00 | — |
| Linux VM | freeze | verify | 0.313 / 0.324 | 0.03 | 0.02 | 0.30 | — |

A fresh proof of the pair took a median 11.135 s on the
Mac and 9.638 s on Linux. An unchanged build with four
workers took 1.254 s and 1.434 s. Offline verification
of the saved result took 0.407 s and 0.324 s. The check
includes the provider in both cases.

## Keep an updated team or a Boolean

[The client](teams.ml) sets up 1,024 teams of varying
sizes. Each odd number of badges from 1 to 511 occurs four
times. There are 262,144 badges in total. `freeze` returns an
updated list for each team. The caller checks all owners
and frozen flags sequentially. `review` asks each worker to
check the result internally. The caller inspects the complete
Boolean array. The two costs include the respective inspections.
The workloads have different result types and memory lifetimes.

Each worker entry point requests eight domains and a grain
of eight. The direct loop uses `Iarray.init` with the same
operation from the checked provider. Reusable workers warm up
before timing and join after timing. One cold batch including
setup and teardown supplies the allocation measurement. The
proof covers both checked units. The native driver is a client
of the pair.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | freeze | direct | 30.946 / 31.411 | 1.00× | 1.00 | 66.4 | 16.008 | 1.00 |
| Mac | freeze | 1 | 30.990 / 31.295 | 1.00× | 1.00 | 66.5 | 16.008 | 1.00 |
| Mac | freeze | 2 | 17.583 / 17.845 | 1.77× | 0.92 | 129.4 | 16.033 | 0.76 |
| Mac | freeze | 4 | 12.849 / 13.584 | 2.31× | 1.09 | 213.1 | 16.034 | 0.74 |
| Mac | freeze | 8 | 11.366 / 11.719 | 2.65× | 1.53 | 279.0 | 16.037 | 0.80 |
| Mac | review | direct | 3.395 / 3.514 | 1.00× | 1.00 | 27.2 | 16.008 | 1.00 |
| Mac | review | 1 | 3.541 / 3.732 | 0.95× | 1.05 | 27.2 | 16.008 | 1.00 |
| Mac | review | 2 | 1.944 / 2.002 | 1.76× | 1.12 | 35.4 | 16.033 | 1.05 |
| Mac | review | 4 | 1.184 / 1.244 | 2.85× | 1.33 | 50.7 | 16.034 | 1.31 |
| Mac | review | 8 | 0.970 / 0.998 | 3.53× | 2.02 | 71.7 | 16.037 | 1.81 |
| Linux VM | freeze | direct | 31.917 / 34.104 | 1.00× | 1.00 | 68.5 | 16.008 | — |
| Linux VM | freeze | 1 | 31.004 / 34.165 | 1.02× | 0.98 | 68.5 | 16.008 | — |
| Linux VM | freeze | 2 | 18.431 / 20.068 | 1.68× | 0.97 | 125.9 | 16.033 | — |
| Linux VM | freeze | 4 | 13.807 / 15.928 | 2.16× | 1.06 | 215.7 | 16.034 | — |
| Linux VM | freeze | 8 | 15.199 / 15.833 | 2.15× | 1.18 | 268.4 | 16.037 | — |
| Linux VM | review | direct | 4.235 / 4.679 | 1.00× | 1.00 | 29.3 | 16.008 | — |
| Linux VM | review | 1 | 4.455 / 4.839 | 0.96× | 1.04 | 29.3 | 16.008 | — |
| Linux VM | review | 2 | 2.554 / 2.810 | 1.62× | 1.19 | 37.2 | 16.033 | — |
| Linux VM | review | 4 | 1.666 / 1.866 | 2.48× | 1.37 | 52.4 | 16.034 | — |
| Linux VM | review | 8 | 2.235 / 2.478 | 1.85× | 1.78 | 70.2 | 16.037 | — |

On the Mac the eight-domain runs took a median 11.719 ms to
return the lists and 0.998 ms to report the Boolean results.
Relative to their own direct loops, speedups were 2.65× and
3.53×. The checks inside the workers used 2.02 times the CPU
and 1.81 times the instructions of the direct check.

In the guest the separate medians for returning lists differ
by less than 0.1 ms between four and eight domains. Eight
won only five of the twelve rounds against four. Its median
paired time ratio to four was 1.006. Peak memory rose from
215.7 to 268.4 MiB. For the Boolean check four won every
round against eight. The paired speedup over direct execution
was 2.48× at four.

Both clients call `suspend_all` and allocate the same bytes
at each capacity. One caller retains all the updated badges
until the sequential checks. The other can release each
list once its worker checks that nobody on the team would
be admitted. At eight domains on the Mac, peak memory was
279.0 MiB and 71.7 MiB respectively. The second interface
cannot supply the caller with the new badges.

## Reproduce

Read the individual observations.

- build-freeze · [Mac](data/build-freeze-mac.json) · [Linux](data/build-freeze-linux.json)
- freeze · [Mac](data/freeze-mac.json) · [Linux](data/freeze-linux.json)
- review · [Mac](data/review-mac.json) · [Linux](data/review-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build freeze --run freeze review
```

For fresh measurements, start at the root of the measured
commit, `2c2931a5`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-freeze.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-freeze-$host.json" --program freeze --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/freeze-$host.json" --program freeze \
  --pair review "$out/review-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
