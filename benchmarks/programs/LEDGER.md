# Does a total fit at every step?

[The ledger](../../examples/ledger/) counts nonnegative
entries and adds positive entries without wrapping. The
[Guide](../../GUIDE.md#how-do-i-prove-a-running-total)
uses two elements to break an ordinary sum.

Process independent accounts in parallel and preserve
the order of entries inside each account. Both folds
beat the direct driver in all twelve rounds at two,
four and eight domains on both systems. The best
capacity depended on the host.

## From source to a checked object

Measured [d37103e3](https://github.com/querygraph/vox/commit/d37103e360486c016da8d06a968dc10407a3d9ec)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Eight claims cover the two scalar folds and their helpers.
Both use a private invariant. Each fold proof includes the
seed, the step and the result. The generated induction runs
over the length of the actual input. A fresh compilation
with no proof tools reproduced the native objects.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | deposits | prove | 5.516 / 5.602 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | deposits | first build | 6.727 / 6.789 | 1.21 | 1.38 | 1.21 | 3.60 |
| Mac | deposits | repeat, 1 worker | 1.598 / 1.608 | 0.29 | 0.22 | 0.69 | 1.47 |
| Mac | deposits | repeat, 4 workers | 0.887 / 0.899 | 0.16 | 0.23 | 0.73 | 1.48 |
| Mac | deposits | verify | 0.316 / 0.319 | 0.06 | 0.05 | 0.38 | 0.27 |
| Linux VM | deposits | prove | 5.392 / 5.411 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | deposits | first build | 6.575 / 6.622 | 1.22 | 1.33 | 1.00 | — |
| Linux VM | deposits | repeat, 1 worker | 1.594 / 1.608 | 0.30 | 0.18 | 1.00 | — |
| Linux VM | deposits | repeat, 4 workers | 0.846 / 0.857 | 0.16 | 0.20 | 1.00 | — |
| Linux VM | deposits | verify | 0.270 / 0.276 | 0.05 | 0.03 | 0.23 | — |

Fresh proofs took 5.516 s at best and 5.602 s at the
median on the Mac. In the guest the figures were 5.392
and 5.411 s. A repeat build with a single worker took
1.608 s at the median on both machines. Four workers
brought that down to 0.899 and 0.857 s, with a small
increase in CPU time. Checking the saved evidence
alone took 0.319 and 0.276 s.

## One million entries in independent accounts

[The driver](statements.ml) prepares 1,024 accounts of
1,024 entries each, including both integer limits. Some
starting balances are one unit below the maximum. The
driver computes the expected counts and balances outside
the measured loop. Each measured call compares the result
for every account with that independent answer.

- `deposits` calls `Ledger.count`. Zero counts as an entry.
- `balances` checks the precondition and calls `Ledger.total`.
  A deposit that would overflow puts the balance at the limit.

One account uses an ordinary left fold in all cases. The
direct version visits accounts with `Iarray.init`. The other
versions use the installed Aurox initializer at a grain of
eight accounts. One domain runs inline. Larger capacities
reuse a pool. The driver owns the outer schedule. The
eight claims concern the ledger functions, independent
of that schedule. The benchmark links the Aurox package
built from the measured revision.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | deposits | direct | 0.933 / 0.948 | 1.00× | 1.00 | 11.0 | 0.008 | 1.00 |
| Mac | deposits | 1 | 0.925 / 0.944 | 1.00× | 1.00 | 11.0 | 0.008 | 1.00 |
| Mac | deposits | 2 | 0.513 / 0.526 | 1.81× | 1.09 | 11.4 | 0.017 | 1.07 |
| Mac | deposits | 4 | 0.289 / 0.296 | 3.21× | 1.15 | 11.8 | 0.019 | 1.15 |
| Mac | deposits | 8 | 0.182 / 0.193 | 4.97× | 1.32 | 12.4 | 0.022 | 1.29 |
| Mac | balances | direct | 1.611 / 1.637 | 1.00× | 1.00 | 11.0 | 0.008 | 1.00 |
| Mac | balances | 1 | 1.616 / 1.632 | 1.00× | 1.00 | 11.0 | 0.008 | 1.00 |
| Mac | balances | 2 | 0.871 / 0.888 | 1.83× | 1.08 | 11.4 | 0.017 | 1.06 |
| Mac | balances | 4 | 0.470 / 0.483 | 3.44× | 1.10 | 11.8 | 0.019 | 1.13 |
| Mac | balances | 8 | 0.276 / 0.286 | 5.69× | 1.23 | 12.4 | 0.022 | 1.25 |
| Linux VM | deposits | direct | 1.346 / 1.365 | 1.00× | 1.00 | 12.6 | 0.008 | — |
| Linux VM | deposits | 1 | 1.349 / 1.371 | 0.99× | 1.01 | 12.5 | 0.008 | — |
| Linux VM | deposits | 2 | 0.805 / 0.828 | 1.64× | 1.14 | 12.9 | 0.017 | — |
| Linux VM | deposits | 4 | 0.531 / 0.565 | 2.44× | 1.25 | 12.9 | 0.019 | — |
| Linux VM | deposits | 8 | 0.718 / 0.789 | 1.73× | 1.89 | 13.2 | 0.022 | — |
| Linux VM | balances | direct | 1.434 / 1.483 | 1.00× | 1.00 | 12.6 | 0.008 | — |
| Linux VM | balances | 1 | 1.453 / 1.482 | 1.00× | 1.00 | 12.5 | 0.008 | — |
| Linux VM | balances | 2 | 0.844 / 0.887 | 1.65× | 1.14 | 12.9 | 0.017 | — |
| Linux VM | balances | 4 | 0.568 / 0.588 | 2.54× | 1.23 | 12.9 | 0.019 | — |
| Linux VM | balances | 8 | 0.714 / 0.800 | 1.90× | 1.78 | 13.2 | 0.022 | — |

On the Mac eight domains counted the deposits in
0.182 ms at best and 0.193 ms at the median. The
balance calculation took 0.276 and 0.286 ms. Direct
medians were 0.948 and 1.637 ms. The paired speedups
were 4.97× and 5.69×. The price of the shorter
elapsed time was 1.32× and 1.23× the direct CPU time
and 1.29× and 1.25× the instructions.

In the guest the best medians came at four domains.
The minimum and median were 0.531 and 0.565 ms for
deposits and 0.568 and 0.588 ms for balances. At
eight domains both took longer and used more CPU.
For balances, moving from four to eight took the CPU
ratio from 1.23 to 1.78.

Both operations allocated 8,200 bytes directly and
22,608 at eight domains on either host. At eight,
peak memory rose from 11.0 to 12.4 MiB on the Mac
and from 12.6 to 13.2 MiB on Linux. The workers share
the input. Each returns one answer per account.

## Reproduce

Read the individual observations.

- build-deposits · [Mac](data/build-deposits-mac.json) · [Linux](data/build-deposits-linux.json)
- deposits · [Mac](data/deposits-mac.json) · [Linux](data/deposits-linux.json)
- balances · [Mac](data/balances-mac.json) · [Linux](data/balances-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build deposits --run deposits balances
```

For fresh measurements, start at the root of the measured
commit, `d37103e3`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-deposits.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-deposits-$host.json" --program deposits --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/deposits-$host.json" --program deposits \
  --pair balances "$out/balances-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
