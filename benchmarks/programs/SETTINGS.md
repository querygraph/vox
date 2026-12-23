# How much work should a worker claim at once?

A [single decoder](../../examples/settings/decoder.ml)
accepts the job count and the grain from its caller. The
[settings proof](../../GUIDE.md#can-the-caller-choose-a-schedule)
allows us to compare two schedules on the very same binary.

Claiming 256 positions at a time won all 72 paired rounds
at two, four and eight domains. For this small decoder I
would still choose one domain. The direct and inline loops
both beat the parallel versions in every round.

## From source to a checked object

Measured [6caf0c15](https://github.com/querygraph/vox/commit/6caf0c155fae6180ab5bfe84a25d5561394970e8)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The check covers a round trip on all four codes, two
worker obligations and 24 scheduler statements. Both the
fresh and pooled entry points accept signed arguments.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | fine | prove | 8.742 / 8.900 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | fine | first build | 10.304 / 10.409 | 1.17 | 1.34 | 1.35 | 3.73 |
| Mac | fine | repeat, 1 worker | 1.840 / 1.871 | 0.21 | 0.17 | 0.45 | 1.50 |
| Mac | fine | repeat, 4 workers | 1.029 / 1.054 | 0.12 | 0.20 | 0.59 | 1.51 |
| Mac | fine | verify | 0.322 / 0.330 | 0.04 | 0.03 | 0.25 | 0.24 |
| Linux VM | fine | prove | 8.369 / 8.846 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | fine | first build | 10.573 / 11.263 | 1.27 | 1.34 | 1.08 | — |
| Linux VM | fine | repeat, 1 worker | 2.043 / 2.147 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | fine | repeat, 4 workers | 1.392 / 1.462 | 0.17 | 0.19 | 1.00 | — |
| Linux VM | fine | verify | 0.302 / 0.316 | 0.04 | 0.02 | 0.29 | — |

One fresh proof covered all the settings in the experiment.
It took a median 8.900 s on the Mac and 8.846 s in the guest.
With four workers, a repeated build took 1.054 s and 1.462 s.
Offline verification of the stored evidence took 0.330 s and
0.316 s. The native trials change only an argument to the
compiled program.

## One position or 256

[The client](sizes.ml) supplies 262,144 codes and asks for
up to eight domains. Both operations use the same pooled
entry point. `fine` uses a grain of one, `coarse` uses a
grain of 256. The cursor needs 262,144 successful claims
in the first case and 1,024 in the second when the batch
uses multiple domains. The final observations of exhaustion
are additional. Both callers inspect every Boolean answer.

Direct execution uses `Iarray.init` with the same round-trip
function. There is no cursor in the direct or one-domain
case. Workers start on a warm-up pass and finish after
timing. The allocation sample includes pool lifetime and
one cold batch.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | fine | direct | 2.790 / 2.874 | 1.00× | 1.00 | 10.3 | 2.000 | 1.00 |
| Mac | fine | 1 | 2.674 / 2.780 | 1.04× | 0.96 | 10.3 | 2.001 | 0.98 |
| Mac | fine | 2 | 30.523 / 32.820 | 0.09× | 19.91 | 62.7 | 8.002 | 5.49 |
| Mac | fine | 4 | 25.093 / 26.738 | 0.11× | 31.05 | 72.9 | 8.003 | 4.90 |
| Mac | fine | 8 | 22.247 / 23.737 | 0.12× | 48.77 | 72.2 | 8.006 | 5.05 |
| Mac | coarse | direct | 2.790 / 2.894 | 1.00× | 1.00 | 10.3 | 2.000 | 1.00 |
| Mac | coarse | 1 | 2.682 / 2.771 | 1.03× | 0.97 | 10.3 | 2.001 | 0.98 |
| Mac | coarse | 2 | 10.904 / 11.941 | 0.24× | 5.95 | 56.7 | 8.002 | 5.15 |
| Mac | coarse | 4 | 8.113 / 8.502 | 0.34× | 6.00 | 80.1 | 8.003 | 4.72 |
| Mac | coarse | 8 | 7.445 / 7.614 | 0.38× | 7.28 | 74.5 | 8.006 | 4.81 |
| Linux VM | fine | direct | 2.952 / 3.315 | 1.00× | 1.00 | 12.5 | 2.000 | — |
| Linux VM | fine | 1 | 2.786 / 3.246 | 1.04× | 0.96 | 12.4 | 2.001 | — |
| Linux VM | fine | 2 | 32.423 / 33.637 | 0.10× | 17.92 | 36.5 | 8.002 | — |
| Linux VM | fine | 4 | 27.395 / 29.096 | 0.11× | 28.86 | 43.0 | 8.003 | — |
| Linux VM | fine | 8 | 31.244 / 31.953 | 0.10× | 36.50 | 54.7 | 8.006 | — |
| Linux VM | coarse | direct | 3.029 / 3.315 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | coarse | 1 | 2.821 / 3.181 | 1.04× | 0.96 | 12.4 | 2.001 | — |
| Linux VM | coarse | 2 | 11.560 / 12.755 | 0.26× | 5.58 | 36.4 | 8.002 | — |
| Linux VM | coarse | 4 | 8.322 / 9.541 | 0.35× | 5.83 | 46.1 | 8.003 | — |
| Linux VM | coarse | 8 | 12.099 / 14.153 | 0.23× | 9.76 | 58.7 | 8.006 | — |

At four domains, divide the time at grain one by the time
at grain 256 in the same round. The median ratio was 3.118
on the Mac and 3.101 in the guest. At eight, these ratios
were 3.085 and 2.246. For the direct and inline pairs,
which use no cursor, the median ratios were within 2% of one.

On the Mac at four domains the CPU ratio to direct execution
fell from 31.05 to 6.00, while the process instruction ratio
moved from 4.90 to 4.72. Concurrent access to the cursor
costs time even when it requires few extra instructions.
The counters alone cannot separate time waiting for the
cursor from other costs of scheduling and collection.

The allocation profiles match exactly at each capacity.
Even the larger grain needs about 6 MiB more than direct
execution when several domains collect the answers.
It leaves the number of positions in the result unchanged.

## Reproduce

Read the individual observations.

- build-fine · [Mac](data/build-fine-mac.json) · [Linux](data/build-fine-linux.json)
- fine · [Mac](data/fine-mac.json) · [Linux](data/fine-linux.json)
- coarse · [Mac](data/coarse-mac.json) · [Linux](data/coarse-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build fine --run fine coarse
```

For fresh measurements, start at the root of the measured
commit, `6caf0c15`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-fine.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-fine-$host.json" --program fine --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/fine-$host.json" --program fine \
  --pair coarse "$out/coarse-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
