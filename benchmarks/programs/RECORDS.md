# What is the cost of a functional record update?

[The badge program](../../examples/records/) suspends every
badge by setting its frozen flag. [The Guide](../../GUIDE.md#two-flags-with-the-same-type)
shows how a second Boolean field can hide a mistake from the
type checker.

The update allocates the same records and lists whether
we inspect one flag or all the fields. At four domains the
full inspection ran 3.02 times as fast on the Mac and 2.54
times as fast in the guest. Eight helped further on the Mac.
The guest gained little from those last four domains.

## From source to a checked object

Measured [65ee8e94](https://github.com/querygraph/vox/commit/65ee8e94600134638c7923b7de6f2b4193f036ed)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

All seven claims refer to the same record definition. Three
Boolean checks use generated cases. A hand proof completes one
generated obligation. Three further laws describe suspension,
transfer and the ordered owners of a whole list.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | badges | prove | 7.335 / 7.584 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | badges | first build | 8.994 / 9.054 | 1.19 | 1.42 | 1.44 | 3.86 |
| Mac | badges | repeat, 1 worker | 1.888 / 1.951 | 0.26 | 0.23 | 0.48 | 1.55 |
| Mac | badges | repeat, 4 workers | 1.004 / 1.049 | 0.14 | 0.25 | 0.63 | 1.57 |
| Mac | badges | verify | 0.305 / 0.309 | 0.04 | 0.04 | 0.23 | 0.22 |
| Linux VM | badges | prove | 7.136 / 7.325 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | badges | first build | 9.387 / 9.644 | 1.31 | 1.40 | 1.07 | — |
| Linux VM | badges | repeat, 1 worker | 2.047 / 2.135 | 0.29 | 0.18 | 1.00 | — |
| Linux VM | badges | repeat, 4 workers | 1.388 / 1.445 | 0.20 | 0.23 | 1.00 | — |
| Linux VM | badges | verify | 0.268 / 0.277 | 0.04 | 0.02 | 0.27 | — |

The foreground wait for an unchanged build dropped from
1.951 to 1.049 seconds on the Mac and from 2.135 to 1.445
seconds on Linux with four workers. Both commands reused
the same evidence. The extra workers also used more CPU
time. Offline verification of an existing result took a
median of about three tenths of a second on either system.

## Look at every field or ask one question

[The client](badges.ml) prepares 1,024 lists of 256 immutable
records. Roles cycle through three values. Owners repeat
after seventeen entries. The two Boolean flags vary independently.

- `badges` runs `suspend_all`, checks the new frozen flag and
  access decision and compares all the remaining fields with
  the input.
- `closed` uses the Boolean property directly, suspending
  every badge and checking that nobody is admitted.

Both compute the updated list. The first client inspects
more fields and retains the original list for comparison.

Each batch assigns 1,024 inputs in chunks of eight. Aurox
0.3.0 supplies the reusable worker pool. The proof covers
the operations on a single input. The surrounding parallel
client and its checks are ordinary native code.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | badges | direct | 3.434 / 3.647 | 1.00× | 1.00 | 26.9 | 16.008 | 1.00 |
| Mac | badges | 1 | 3.396 / 3.581 | 1.00× | 1.00 | 26.9 | 16.008 | 1.00 |
| Mac | badges | 2 | 1.928 / 1.994 | 1.80× | 1.10 | 35.3 | 16.033 | 0.97 |
| Mac | badges | 4 | 1.132 / 1.164 | 3.02× | 1.26 | 50.7 | 16.034 | 1.28 |
| Mac | badges | 8 | 0.897 / 0.919 | 3.86× | 1.87 | 73.1 | 16.037 | 1.67 |
| Mac | closed | direct | 3.309 / 3.463 | 1.00× | 1.00 | 26.9 | 16.008 | 1.00 |
| Mac | closed | 1 | 3.280 / 3.484 | 0.99× | 1.01 | 26.9 | 16.008 | 1.00 |
| Mac | closed | 2 | 1.908 / 1.949 | 1.78× | 1.11 | 35.3 | 16.033 | 0.97 |
| Mac | closed | 4 | 1.091 / 1.119 | 3.10× | 1.22 | 50.8 | 16.034 | 1.25 |
| Mac | closed | 8 | 0.885 / 0.911 | 3.84× | 1.87 | 72.6 | 16.037 | 1.72 |
| Linux VM | badges | direct | 4.726 / 4.896 | 1.00× | 1.00 | 29.0 | 16.008 | — |
| Linux VM | badges | 1 | 4.499 / 4.968 | 0.99× | 1.01 | 29.0 | 16.008 | — |
| Linux VM | badges | 2 | 2.845 / 2.916 | 1.65× | 1.17 | 37.2 | 16.033 | — |
| Linux VM | badges | 4 | 1.852 / 1.909 | 2.54× | 1.37 | 51.9 | 16.034 | — |
| Linux VM | badges | 8 | 1.728 / 1.891 | 2.60× | 1.93 | 72.9 | 16.037 | — |
| Linux VM | closed | direct | 4.385 / 4.729 | 1.00× | 1.00 | 29.0 | 16.008 | — |
| Linux VM | closed | 1 | 4.595 / 4.810 | 0.98× | 1.02 | 29.0 | 16.008 | — |
| Linux VM | closed | 2 | 2.726 / 2.863 | 1.65× | 1.17 | 37.2 | 16.033 | — |
| Linux VM | closed | 4 | 1.835 / 1.885 | 2.48× | 1.36 | 51.9 | 16.034 | — |
| Linux VM | closed | 8 | 1.827 / 1.952 | 2.41× | 2.01 | 71.2 | 16.037 | — |

Two, four and eight domains each beat the direct loop in
all twelve rounds for both clients on each host. For the
full comparison the jump from four to eight changed the
Linux median by just 0.018 ms. For `closed` it cost 0.067 ms.
Those differences are small compared with the spread of
the individual runs.

Going from the direct loop to eight domains added 30,688
allocated bytes per batch on both systems. The process
needed more room to run. Peak resident memory for the full
comparison rose from 26.9 to 73.1 MiB on the Mac and from
29.0 to 72.9 MiB in the guest. On the Mac the eight workers
together used about 1.87 times the CPU time of a direct run.

## Reproduce

Read the individual observations.

- build-badges · [Mac](data/build-badges-mac.json) · [Linux](data/build-badges-linux.json)
- badges · [Mac](data/badges-mac.json) · [Linux](data/badges-linux.json)
- closed · [Mac](data/closed-mac.json) · [Linux](data/closed-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build badges --run badges closed
```

For fresh measurements, start at the root of the measured
commit, `65ee8e94`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-badges.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-badges-$host.json" --program badges --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/badges-$host.json" --program badges \
  --pair closed "$out/closed-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
