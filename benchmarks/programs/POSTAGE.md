# Do invalid baskets cost less?

[The rate library](../../examples/postage/rate.mli)
charges 499 cents on orders below 5,000. Larger orders,
including exactly 5,000, qualify for free shipping.
[The cart](../../examples/postage/cart.ml) also handles
negative amounts. [Make CI keep the rule](../../GUIDE.md#can-ci-catch-a-deleted-contract).

The test removed the price rule and changed the fee
at the boundary. A coverage report still showed five
functions with direct claims. Requiring the rule caught
its absence. Restoring it gave a concrete failure on a
5,000-cent order. The repaired version passed 18,434
checks in the compiled client.

## What it costs to prove a price

Measured [7b592274](https://github.com/querygraph/vox/commit/7b5922749ba5192e3c11e0f88bf771cc1e4d4650)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Three library claims cover the input test, the standard
fee predicate and the actual price. Two caller claims
cover the checkout and the question of which subtotals
get an answer. The timings measure proving, building and
replaying the two modules as one target. The separate
`--expect` check reads these verified claims. It does
not change the proof or the native program.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | postage | prove | 5.579 / 5.702 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | postage | first build | 6.850 / 7.000 | 1.22 | 1.63 | 1.00 | 3.09 |
| Mac | postage | repeat, 1 worker | 1.631 / 1.646 | 0.29 | 0.36 | 0.29 | 1.18 |
| Mac | postage | repeat, 4 workers | 0.905 / 0.918 | 0.16 | 0.38 | 0.30 | 1.18 |
| Mac | postage | verify | 0.294 / 0.297 | 0.05 | 0.07 | 0.15 | 0.19 |
| Linux VM | postage | prove | 5.396 / 5.495 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | postage | first build | 6.526 / 6.649 | 1.21 | 1.48 | 1.00 | — |
| Linux VM | postage | repeat, 1 worker | 1.477 / 1.519 | 0.28 | 0.26 | 0.68 | — |
| Linux VM | postage | repeat, 4 workers | 0.790 / 0.806 | 0.15 | 0.27 | 0.68 | — |
| Linux VM | postage | verify | 0.248 / 0.253 | 0.05 | 0.04 | 0.14 | — |

The median proof took 5.702 s on the Mac and
5.495 s in the guest. Four workers took 0.918 and
0.806 s for a repeat build. With one worker the
medians were 1.646 and 1.519 s. The four-worker
build used slightly more CPU and the two Mac
instruction ratios both rounded to 1.18. Verifying
stored evidence took 0.297 and 0.253 s.

## A mix of valid and invalid subtotals

[The driver](postage.ml) prepares 262,144 subtotals
before timing. Each request calls `Cart.postage` and
compares the result with an independent calculation.
The [batch loop](runner.ml) collects the Boolean
answers into an array.

- `postage` cycles through valid amounts from zero to
  9,999 cents.
- `refunds` uses equal numbers of valid and negative
  amounts, including the signed limits and the two
  subtotals on either side of the fee change.

Valid orders return `Some fee`, including `Some 0` for
free shipping. Negative amounts return `None`. Results
are checked in the same order on every schedule. The
two runs use the same library, client and driver.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | postage | direct | 3.516 / 3.659 | 1.00× | 1.00 | 25.3 | 2.000 | 1.00 |
| Mac | postage | 1 | 3.697 / 3.868 | 0.94× | 1.06 | 25.3 | 2.000 | 1.06 |
| Mac | postage | 2 | 4.760 / 5.263 | 0.70× | 1.94 | 52.8 | 4.002 | 1.64 |
| Mac | postage | 4 | 3.990 / 4.351 | 0.84× | 2.04 | 58.2 | 4.003 | 1.73 |
| Mac | postage | 8 | 4.082 / 4.302 | 0.85× | 2.44 | 59.1 | 4.006 | 2.01 |
| Mac | refunds | direct | 3.003 / 3.120 | 1.00× | 1.00 | 21.3 | 2.000 | 1.00 |
| Mac | refunds | 1 | 3.196 / 3.322 | 0.95× | 1.06 | 21.3 | 2.000 | 1.07 |
| Mac | refunds | 2 | 3.982 / 4.412 | 0.72× | 1.98 | 44.7 | 4.002 | 1.69 |
| Mac | refunds | 4 | 3.492 / 3.809 | 0.84× | 2.11 | 53.2 | 4.003 | 1.69 |
| Mac | refunds | 8 | 3.507 / 3.804 | 0.81× | 2.67 | 58.1 | 4.006 | 1.82 |
| Linux VM | postage | direct | 3.880 / 4.138 | 1.00× | 1.00 | 27.4 | 2.000 | — |
| Linux VM | postage | 1 | 4.165 / 4.591 | 0.92× | 1.08 | 27.5 | 2.000 | — |
| Linux VM | postage | 2 | 5.347 / 6.201 | 0.69× | 2.12 | 33.8 | 4.002 | — |
| Linux VM | postage | 4 | 5.811 / 6.298 | 0.66× | 2.77 | 40.0 | 4.003 | — |
| Linux VM | postage | 8 | 6.449 / 8.053 | 0.52× | 4.29 | 40.3 | 4.006 | — |
| Linux VM | refunds | direct | 3.363 / 3.860 | 1.00× | 1.00 | 23.5 | 2.000 | — |
| Linux VM | refunds | 1 | 3.769 / 3.972 | 0.98× | 1.08 | 23.5 | 2.000 | — |
| Linux VM | refunds | 2 | 4.894 / 5.677 | 0.71× | 2.17 | 33.6 | 4.002 | — |
| Linux VM | refunds | 4 | 4.773 / 5.608 | 0.71× | 2.72 | 36.7 | 4.003 | — |
| Linux VM | refunds | 8 | 6.969 / 7.482 | 0.51× | 4.65 | 38.2 | 4.006 | — |

The direct loop won all 72 pairs against two or
more workers on each host. For valid subtotals its
median was 3.659 ms on the Mac and 4.138 ms in the
guest. For the mixed input the medians were 3.120
and 3.860 ms. The mixed batch finished first in
twelve direct pairs on the Mac and eleven on Linux.
For a valid subtotal the cart must compute a fee.
A negative subtotal takes the rejection branch.

At eight domains on valid orders the Mac used 2.44
times the direct CPU and 2.01 times the instructions.
The guest used 4.29 times the direct CPU. Peak memory
reached 59.1 and 40.3 MiB. Both inputs allocated
4,200,528 bytes at eight domains and 2,097,160 directly.

All rounds are included. Photos was using about
one CPU when the Mac trial started. Publishing work
overlapped the measurements and the release builds
began during the guest trial. Its last two first
builds took 9.56 and 11.27 s, compared with 6.53
to 6.92 s in the first eight. Treat the guest
numbers as measurements under load. Small differences
and comparisons of the hosts are inconclusive.

## Reproduce

Read the individual observations.

- build-postage · [Mac](data/build-postage-mac.json) · [Linux](data/build-postage-linux.json)
- postage · [Mac](data/postage-mac.json) · [Linux](data/postage-linux.json)
- refunds · [Mac](data/refunds-mac.json) · [Linux](data/refunds-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build postage --run postage refunds
```

For fresh measurements, start at the root of the measured
commit, `7b592274`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-postage.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-postage-$host.json" --program postage --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/postage-$host.json" --program postage \
  --pair refunds "$out/refunds-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
