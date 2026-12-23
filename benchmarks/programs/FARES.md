# Does it cost more to check the promise itself?

[The ticket library](../../examples/fares/fare.ml) charges
250 cents for ages 12 through 64. [The gate](../../examples/fares/gate.ml)
refuses negative ages. A change to a private helper can
let an adult ride for free while the proof still passes.
[Record the rule and catch the change](../../GUIDE.md#has-the-promise-itself-changed).

`--expect` compares the names in a contract. `--review`
compares the typed definitions behind those names. How
much longer does the second question take?

## Compare a name with a reviewed definition

Measured [3f78227a](https://github.com/querygraph/vox/commit/3f78227a2d2b751f042083d3fd6105301aeb192c)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the counters. Each trial first proves the program,
then makes twelve pairs of repeat checks that reuse the
proof. One side asks for the named rule. The other asks
for the same rule and its approved digest. The first pair
warms the cache and stays out of the summary.

`Fare.ticket` appears in two proofs, the library alone and
the gate that calls it. `Privacy.search` is a selection from
[the TypeSec exercise](../../editors/vscode/example/privacy.ml).
Times are the minimum and median in seconds. The last four
columns divide the review by the name check in each pair.

| System | Function | Copies | Name (s) | Review (s) | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | Fare.ticket | 2 | 0.981 / 1.008 | 0.995 / 1.009 | 0.995 | 0.996 | 1.011 | 1.001 |
| Mac | Privacy.search | 1 | 0.903 / 0.917 | 0.912 / 0.920 | 1.003 | 1.001 | 0.991 | 1.001 |
| Linux VM | Fare.ticket | 2 | 0.880 / 0.895 | 0.871 / 0.887 | 0.994 | 0.994 | 0.999 | — |
| Linux VM | Privacy.search | 1 | 0.786 / 0.798 | 0.783 / 0.809 | 1.017 | 1.009 | 0.999 | — |

The medians differ by at most 11 ms on checks that take
0.8 to 1.0 s. The paired ratios run from 0.994 to 1.017,
on both sides of one. The Mac executed 0.1% more
instructions for the review. These runs can't separate
the wall time of a review from the noise. Both hosts
computed the same digest for each contract.

The digest covers the typed expressions of the predicates
and their helpers. Two different expressions can mean the
same thing, and Vox will still report a change. A matching
digest says that the reviewed definitions are the ones in
the proof. Whether they say what you want is up to the
person who reads them.

## What it costs to prove a fare

Four library claims cover the predicates and one covers the
price. Two more cover the gate. The build ratios use a fresh
proof in the same round.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | fares | prove | 5.787 / 5.931 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | fares | first build | 7.134 / 7.223 | 1.22 | 1.62 | 1.00 | 3.08 |
| Mac | fares | repeat, 1 worker | 1.651 / 1.690 | 0.28 | 0.36 | 0.30 | 1.18 |
| Mac | fares | repeat, 4 workers | 0.918 / 0.938 | 0.16 | 0.38 | 0.31 | 1.17 |
| Mac | fares | verify | 0.303 / 0.312 | 0.05 | 0.08 | 0.14 | 0.19 |
| Linux VM | fares | prove | 5.561 / 5.848 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | fares | first build | 6.586 / 7.122 | 1.20 | 1.45 | 1.00 | — |
| Linux VM | fares | repeat, 1 worker | 1.489 / 1.542 | 0.27 | 0.25 | 0.68 | — |
| Linux VM | fares | repeat, 4 workers | 0.790 / 0.867 | 0.15 | 0.27 | 0.68 | — |
| Linux VM | fares | verify | 0.253 / 0.262 | 0.05 | 0.04 | 0.14 | — |

## Common ages and the edges of the price table

[The driver](fares.ml) prepares 262,144 ages before timing.
Each request calls `Gate.buy` and compares the result with
an independent calculation.

- `fares` cycles through ages from zero to 95.
- `thresholds` repeats the ages on either side of 12 and 65,
  zero, minus one and the two integer limits.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | fares | direct | 3.380 / 3.545 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | fares | 1 | 3.452 / 3.546 | 0.99× | 1.01 | 14.3 | 2.000 | 1.03 |
| Mac | fares | 2 | 3.871 / 4.497 | 0.77× | 1.83 | 39.7 | 4.002 | 1.53 |
| Mac | fares | 4 | 3.919 / 4.095 | 0.87× | 2.03 | 51.2 | 4.003 | 1.56 |
| Mac | fares | 8 | 3.854 / 4.192 | 0.83× | 2.56 | 57.8 | 4.006 | 1.68 |
| Mac | thresholds | direct | 3.108 / 3.238 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | thresholds | 1 | 3.248 / 3.310 | 0.98× | 1.02 | 14.3 | 2.000 | 1.03 |
| Mac | thresholds | 2 | 4.109 / 4.558 | 0.71× | 2.01 | 44.8 | 4.002 | 1.58 |
| Mac | thresholds | 4 | 3.436 / 4.026 | 0.82× | 2.15 | 53.1 | 4.003 | 1.59 |
| Mac | thresholds | 8 | 3.645 / 3.952 | 0.80× | 2.73 | 53.8 | 4.006 | 1.70 |
| Linux VM | fares | direct | 2.786 / 2.844 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | fares | 1 | 2.815 / 2.850 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | fares | 2 | 3.722 / 3.845 | 0.74× | 1.99 | 25.6 | 4.002 | — |
| Linux VM | fares | 4 | 3.949 / 4.133 | 0.69× | 2.73 | 30.9 | 4.003 | — |
| Linux VM | fares | 8 | 5.883 / 6.023 | 0.47× | 4.69 | 32.8 | 4.006 | — |
| Linux VM | thresholds | direct | 2.645 / 2.716 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | thresholds | 1 | 2.653 / 2.675 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | thresholds | 2 | 3.588 / 3.911 | 0.70× | 2.06 | 25.6 | 4.002 | — |
| Linux VM | thresholds | 4 | 3.884 / 4.265 | 0.65× | 2.86 | 30.6 | 4.003 | — |
| Linux VM | thresholds | 8 | 5.650 / 5.882 | 0.47× | 4.75 | 32.7 | 4.006 | — |

The direct loop won all 72 pairs against two or more
workers on each host. Against
a single worker it won 17 of 24 on the Mac and 13 of 24
in the guest. One comparison and a small option are too
little work to pay for a pool. Eight domains used 2.56
times the direct CPU on the Mac and 4.69 times in the
guest on ordinary ages.

All rounds are included. Another container was using more
than four CPUs when the Mac build trial started and about
0.4 during the native trial. It had ended by the last
reading, after the reviews. The first Mac build took 8.05 s
and the last eight took 7.13 to 7.35 s. The guest's five-minute
load average fell from 5.41 to 3.24 over its run. Small
differences and comparisons of the hosts are inconclusive.

## Reproduce

Read the individual observations.

- predicates · [Mac](data/predicates-mac.json) · [Linux](data/predicates-linux.json)
- build-fares · [Mac](data/build-fares-mac.json) · [Linux](data/build-fares-linux.json)
- fares · [Mac](data/fares-mac.json) · [Linux](data/fares-linux.json)
- thresholds · [Mac](data/thresholds-mac.json) · [Linux](data/thresholds-linux.json)

To regenerate the tables, use a checkout containing this
report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/predicate_report.py
python3 -B benchmarks/programs/report.py \
  --build fares --run fares thresholds
python3 -B benchmarks/programs/test_predicate_report.py
```

For fresh measurements, start at the root of the measured
commit, `3f78227a`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-fares.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-fares-$host.json" --program fares --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/fares-$host.json" --program fares \
  --pair thresholds "$out/thresholds-$host.json" --rounds 12 --runs 16
python3 -B benchmarks/programs/predicate_cost.py "$out/predicates-$host.json"
printf '%s\n' "$out"
```

To summarize new results from both hosts, put the eight files
in one directory and add `--data` with its path to each of
the two table commands.
