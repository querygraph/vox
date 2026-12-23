# Where does the search stop?

The [latency monitor](../../examples/latency/timings.ml)
asks which request first exceeded its budget. Is it
worth sharing a batch of such queries across domains?
The answer depends on how far each search has to go.

Where the first match occurs changes the decision.
For an early hit, direct execution won every pair
against two, four and eight domains on both systems.
For the full scan, the best measured choices were
eight domains on the Mac and four in the guest.

## Check the rule at one position

Measured [de864d50](https://github.com/querygraph/vox/commit/de864d5018264f0ddce975d5eace2fc4cf8818fc)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Five claims check two scalar functions and three
searches. [A Boolean condition](../../examples/latency/timings.mli)
rules out returning a request exactly on budget.
[See the distinction](../../GUIDE.md#which-request-was-slow-first)
on an input with a single reading. The search module
links with the standard library alone.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | early | prove | 4.791 / 4.837 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | early | first build | 5.961 / 5.994 | 1.24 | 1.71 | 1.00 | 3.62 |
| Mac | early | repeat, 1 worker | 1.540 / 1.550 | 0.32 | 0.41 | 0.30 | 1.47 |
| Mac | early | repeat, 4 workers | 0.849 / 0.855 | 0.18 | 0.44 | 0.31 | 1.47 |
| Mac | early | verify | 0.280 / 0.284 | 0.06 | 0.08 | 0.17 | 0.24 |
| Linux VM | early | prove | 4.536 / 4.584 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | early | first build | 5.582 / 5.626 | 1.23 | 1.53 | 1.00 | — |
| Linux VM | early | repeat, 1 worker | 1.419 / 1.430 | 0.31 | 0.29 | 0.68 | — |
| Linux VM | early | repeat, 4 workers | 0.751 / 0.762 | 0.17 | 0.31 | 0.68 | — |
| Linux VM | early | verify | 0.241 / 0.244 | 0.05 | 0.05 | 0.15 | — |

Both kernels checked the five claims in 4.837 seconds
on the Mac and 4.584 in the guest at the median. Reading
the tool files with four workers brought a repeat below
a second on both systems. The Mac used the same number
of instructions within the resolution of the table.
Offline verification took 0.284 and 0.244 seconds.

Colima restarted during an earlier run. We discarded
the partial Linux observations and repeated the full
experiment on both systems with 16 virtual CPUs.
The Mac ran the native batches faster on the repeat.
The early and late searches still favored different
ways of dividing the work.

## Give each history to one worker

[The driver](requests.ml) prepares 1,024 histories of
1,024 requests each. The outer batch belongs to this
driver. It can run directly or use a pool with eight
histories per chunk. It checks all 1,024 optional answers
against the construction of the input in every batch.

- `early` places the first violation at a position from
  zero through seven, with equal frequency. This needs
  4,608 tests per batch.
- `last` splits the histories equally between a hit in
  the very last slot and no violation. This needs
  1,048,576 tests per batch.

Both use the same checked object. Its proof covers the
individual searches. The input generator, outer schedule
and result comparisons are part of the measurement.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | early | direct | 0.030 / 0.032 | 1.00× | 1.00 | 11.2 | 0.023 | 1.00 |
| Mac | early | 1 | 0.030 / 0.032 | 0.98× | 1.02 | 11.2 | 0.023 | 1.00 |
| Mac | early | 2 | 0.049 / 0.053 | 0.61× | 2.75 | 11.7 | 0.033 | 1.17 |
| Mac | early | 4 | 0.054 / 0.058 | 0.56× | 4.49 | 12.0 | 0.034 | 1.35 |
| Mac | early | 8 | 0.068 / 0.075 | 0.41× | 9.06 | 12.6 | 0.037 | 1.68 |
| Mac | last | direct | 0.785 / 0.798 | 1.00× | 1.00 | 11.1 | 0.016 | 1.00 |
| Mac | last | 1 | 0.595 / 0.615 | 1.31× | 0.77 | 11.1 | 0.016 | 1.00 |
| Mac | last | 2 | 0.337 / 0.348 | 2.31× | 0.84 | 11.5 | 0.025 | 1.08 |
| Mac | last | 4 | 0.198 / 0.203 | 3.98× | 0.89 | 11.9 | 0.026 | 1.16 |
| Mac | last | 8 | 0.135 / 0.143 | 5.67× | 1.06 | 12.5 | 0.029 | 1.31 |
| Linux VM | early | direct | 0.031 / 0.035 | 1.00× | 1.00 | 12.8 | 0.023 | — |
| Linux VM | early | 1 | 0.033 / 0.034 | 1.02× | 0.98 | 12.8 | 0.023 | — |
| Linux VM | early | 2 | 0.080 / 0.093 | 0.37× | 3.78 | 13.1 | 0.033 | — |
| Linux VM | early | 4 | 0.214 / 0.229 | 0.15× | 9.42 | 13.0 | 0.034 | — |
| Linux VM | early | 8 | 0.496 / 0.591 | 0.06× | 23.11 | 13.1 | 0.037 | — |
| Linux VM | last | direct | 1.095 / 1.182 | 1.00× | 1.00 | 12.6 | 0.016 | — |
| Linux VM | last | 1 | 0.637 / 0.661 | 1.77× | 0.56 | 12.7 | 0.016 | — |
| Linux VM | last | 2 | 0.418 / 0.426 | 2.75× | 0.66 | 12.9 | 0.025 | — |
| Linux VM | last | 4 | 0.384 / 0.403 | 2.91× | 0.87 | 12.9 | 0.026 | — |
| Linux VM | last | 8 | 0.587 / 0.623 | 1.88× | 1.30 | 12.9 | 0.029 | — |

The direct case and the one-domain scheduler follow
different code paths. With a full scan, even one domain
beat the direct case in all twelve pairs on each host.
To isolate the gain from adding workers, compare against
that one domain too. Eight domains on the Mac finished
5.67× as fast as direct execution and 4.38× as fast as
one domain. Four in the guest reached 2.91× and 1.65×.
Each won all twelve pairs against each baseline.

The Mac spent 1.06 times the direct CPU time at eight
domains on full scans and 9.06 times as much on early
hits. The instruction ratios were 1.31 and 1.68.
Both inputs contained the same number of requests.
A full scan visited over 227 times as many positions.

Allocation went the other way. Every early search
returned an index. Half the full scans returned none.
That saved 8,192 bytes per batch on both hosts at every
domain count. Direct execution allocated 24,584 and
16,392 bytes respectively. Eight domains added
14,408 bytes to either batch.

## Reproduce

Read the individual observations.

- build-early · [Mac](data/build-early-mac.json) · [Linux](data/build-early-linux.json)
- early · [Mac](data/early-mac.json) · [Linux](data/early-linux.json)
- last · [Mac](data/last-mac.json) · [Linux](data/last-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build early --run early last
```

For fresh measurements, start at the root of the measured
commit, `de864d50`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-early.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-early-$host.json" --program early --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/early-$host.json" --program early \
  --pair last "$out/last-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
