# Price or position?

The [offer example](../../examples/offers/quotes.ml)
has two searches under the same budget. One returns the
price directly. The other returns a position the caller
can use to look up the price. [Try both](../../GUIDE.md#which-offer-should-i-take).

On the Mac, the median paired times for returning a price
and looking up its position differed by less than 2% at
every setting. In the Linux VM, the position followed by
a read won every pair through four domains. Neither path
allocated fewer bytes.

## Build both functions together

Measured [68a62dc6](https://github.com/querygraph/vox/commit/68a62dc6f8eef0a2d72f0ba43fa407ec96df7ae0)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Vox checks five claims. They cover the budget, the rule
at one position, the two searches and an example of
searching through optional data. The first two searches
have the same guard and the same criterion. The third
one can return `Some None` when a price is missing.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | price | prove | 5.245 / 5.318 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | price | first build | 6.466 / 6.608 | 1.24 | 1.70 | 1.00 | 3.61 |
| Mac | price | repeat, 1 worker | 1.651 / 1.666 | 0.31 | 0.40 | 0.30 | 1.46 |
| Mac | price | repeat, 4 workers | 0.914 / 0.928 | 0.17 | 0.43 | 0.31 | 1.46 |
| Mac | price | verify | 0.303 / 0.311 | 0.06 | 0.08 | 0.17 | 0.25 |
| Linux VM | price | prove | 4.780 / 4.918 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | price | first build | 5.924 / 6.036 | 1.23 | 1.52 | 1.00 | — |
| Linux VM | price | repeat, 1 worker | 1.478 / 1.541 | 0.31 | 0.29 | 0.69 | — |
| Linux VM | price | repeat, 4 workers | 0.803 / 0.823 | 0.17 | 0.31 | 0.69 | — |
| Linux VM | price | verify | 0.256 / 0.265 | 0.05 | 0.05 | 0.15 | — |

A fresh proof took 5.318 s on the Mac and 4.918 s in
the guest at the median. Four workers read the tool files
for a repeat in 0.928 and 0.823 s. On the Mac they used
about as many instructions as a one-worker repeat. Checking
the saved record offline took 0.311 and 0.265 s.

## Retrieve the first acceptable price

[The driver](bids.ml) prepares 1,024 queues in equal
numbers of four kinds.

| Length | First affordable price | Tests per queue |
| ---: | --- | ---: |
| 0 | Absent | 0 |
| 8 | Second offer | 2 |
| 1,024 | Last offer | 1,024 |
| 1,024 | Absent | 1,024 |

Each batch uses 524,800 predicate calls across 512 hits
and 512 misses. In the short queues, six affordable
offers follow the winner. Other entries are negative
or over budget. Both paths check every final answer
against the expected price calculated before timing.

- `price` takes the result of `Quotes.price` as it stands.
- `locate` takes the result of `Quotes.position`. A present
  index leads to a read and an optional price.

The direct driver visits all queues itself. The parallel
driver uses a pool with eight queues per chunk. Both
measurements use one executable. The proofs cover
individual searches. The extra lookup, outer driver
and result checks are part of the client.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | price | direct | 0.740 / 0.748 | 1.00× | 1.00 | 6.8 | 0.016 | 1.00 |
| Mac | price | 1 | 0.741 / 0.756 | 1.00× | 1.00 | 6.8 | 0.016 | 1.00 |
| Mac | price | 2 | 0.410 / 0.416 | 1.79× | 1.09 | 7.3 | 0.025 | 1.08 |
| Mac | price | 4 | 0.234 / 0.244 | 3.07× | 1.17 | 7.8 | 0.026 | 1.19 |
| Mac | price | 8 | 0.157 / 0.171 | 4.42× | 1.41 | 8.7 | 0.029 | 1.39 |
| Mac | locate | direct | 0.744 / 0.751 | 1.00× | 1.00 | 6.8 | 0.016 | 1.00 |
| Mac | locate | 1 | 0.733 / 0.741 | 1.01× | 0.99 | 6.8 | 0.016 | 1.00 |
| Mac | locate | 2 | 0.406 / 0.413 | 1.82× | 1.07 | 7.3 | 0.025 | 1.08 |
| Mac | locate | 4 | 0.232 / 0.240 | 3.16× | 1.14 | 7.8 | 0.026 | 1.19 |
| Mac | locate | 8 | 0.154 / 0.170 | 4.48× | 1.39 | 8.6 | 0.029 | 1.39 |
| Linux VM | price | direct | 0.732 / 0.848 | 1.00× | 1.00 | 8.6 | 0.016 | — |
| Linux VM | price | 1 | 0.768 / 0.794 | 1.05× | 0.95 | 8.6 | 0.016 | — |
| Linux VM | price | 2 | 0.442 / 0.458 | 1.81× | 1.01 | 9.0 | 0.025 | — |
| Linux VM | price | 4 | 0.415 / 0.453 | 1.86× | 1.38 | 9.1 | 0.026 | — |
| Linux VM | price | 8 | 0.612 / 0.669 | 1.22× | 2.05 | 9.6 | 0.029 | — |
| Linux VM | locate | direct | 0.528 / 0.555 | 1.00× | 1.00 | 8.6 | 0.016 | — |
| Linux VM | locate | 1 | 0.578 / 0.608 | 0.93× | 1.07 | 8.8 | 0.016 | — |
| Linux VM | locate | 2 | 0.339 / 0.389 | 1.44× | 1.23 | 8.9 | 0.025 | — |
| Linux VM | locate | 4 | 0.370 / 0.391 | 1.46× | 1.66 | 9.2 | 0.026 | — |
| Linux VM | locate | 8 | 0.564 / 0.650 | 0.85× | 2.55 | 9.6 | 0.029 | — |

Choose the interface for the information the caller needs.
On the Mac, the eight-domain driver checked all 1,024
answers in about 0.17 ms either way. It used about 1.4 times
the CPU and instructions of direct execution for a paired
speedup of 4.42× or 4.48×.

The extra read happens only on the 512 hits. In the guest,
returning the item took 1.466 times as long as returning a
position and reading it in the median direct pair.
At four domains the ratio was 1.140. Eight domains cost
more CPU and elapsed time than four on both paths in the
guest. Allocation was identical between implementations
at each setting, from 16,392 bytes directly to 30,800 at
eight domains. The checked objects matched independent
native builds. These results give no general cost for a
library call in isolation.

Two earlier trials overlapped a busy job on the host.
For example, eight domains on the position path in the
guest ranged from 0.47× to 0.81× direct. We repeated the
whole experiment after the competing parallel work ended.
The tables include every round of that repeat. Background
activity included a transfer at the start and a separate
process using about one guest CPU near the end.

## Reproduce

Read the individual observations.

- build-price · [Mac](data/build-price-mac.json) · [Linux](data/build-price-linux.json)
- price · [Mac](data/price-mac.json) · [Linux](data/price-linux.json)
- locate · [Mac](data/locate-mac.json) · [Linux](data/locate-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build price --run price locate
```

For fresh measurements, start at the root of the measured
commit, `68a62dc6`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-price.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-price-$host.json" --program price --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/price-$host.json" --program price \
  --pair locate "$out/locate-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
