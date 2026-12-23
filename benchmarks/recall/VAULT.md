# The cost of an authorized search

How much does a caller pay for the first eight public notes?
We measured [TypeSec 1.1.0](https://github.com/querygraph/typesec/releases/tag/v1.1.0)
with [Aurox 0.3.0](https://github.com/querygraph/vox/releases/tag/v0.3.0)
on 8,192 text matches. Every full read returned the same records,
in order and without redaction stubs.

**Keep the sequential default for this workload.** The eight-domain
read used 30–38% more CPU time in the paired comparisons. On the
Mac we could speed up the selection of IDs from a prepared sparse
array. The agent still had to construct that array for every query.

## Where the bytes go

Each entry counts allocated bytes for one profiled request. Every
measurement of the same case on the two 64-bit hosts gave the
same count. The number in parentheses is the requested domain
budget, including the caller.

| Operation | Selector | 1 in 64 public | All public |
| --- | --- | ---: | ---: |
| full | Sequential | 4,009,544 | 4,461,128 |
| full | Vox (1) | 5,184,936 | 5,313,960 |
| full | Vox (8) | 5,192,848 | 5,321,872 |
| ranked | Sequential | 11,800 | 463,384 |
| ranked | Vox (1) | 1,187,192 | 1,316,216 |
| ranked | Vox (8) | 1,195,104 | 1,324,128 |
| store | Separate stage | 3,997,888 | 3,997,888 |
| freeze | Separate stage | 1,179,816 | 1,179,816 |
| search | Vox (1) | 3,264 | 132,288 |
| search | Vox (8) | 11,176 | 140,200 |

The eight-domain read on sparse data allocated **1,183,304 more
bytes** than the default. The difference was identical when a
fixed ranking took the place of the store query. Its largest
component was the [conversion to an immutable array](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/vox/typesec_vox.ml).

We [varied the candidate count](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/recall/vault_sizes.py) in a temporary copy
of the fixture, with the same installed libraries. Both label
distributions on both hosts gave the following counts for conversion
alone. At these seven sizes they fit **144 bytes per candidate plus
168 bytes** exactly.

| Candidates | 512 | 1,024 | 2,048 | 4,096 | 8,192 | 16,384 | 32,768 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Bytes | 73,896 | 147,624 | 295,080 | 589,992 | 1,179,816 | 2,359,464 | 4,718,760 |

One way to account for 144 bytes in this build is six words for
the [facts record](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/memory/visibility.ml),
eight for the [search row](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/vox/recall.ml),
three for a list cell and one for the array slot. The first three
counts include block headers. At eight bytes per word that totals
144 bytes. This calculation explains the observed slope. The
profiler counts words and cannot attribute the total to those
individual sites.

Skipping only the intermediate list would save at most 192 KiB
of the 5,071 KiB allocated by this sparse read, assuming no
replacement cost. The larger question is how many records need
conversion. Any change must preserve the authorized ranking,
including duplicates, and the precise validity, retention,
quarantine, purpose and space checks for **this** request.

## Wall time, CPU time and peak memory

Times are milliseconds per full read. CPU time is the median
across batches and includes all domains. Peak is the median
process high-water mark in MiB. The last two columns compare
with the sequential vault. Values above one cost more.

| Host | Public | Selector | Min | Median | CPU | Peak | Paired time | Paired CPU |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | 1 in 64 | Sequential | 16.32 | 18.99 | 16.52 | 15.6 | 1.000 | 1.000 |
| Mac | 1 in 64 | Vox (1) | 19.71 | 28.06 | 19.42 | 17.8 | 1.121 | 1.149 |
| Mac | 1 in 64 | Vox (8) | 19.23 | 21.40 | 21.57 | 21.0 | 1.086 | 1.303 |
| Mac | All | Sequential | 15.79 | 22.02 | 16.16 | 15.6 | 1.000 | 1.000 |
| Mac | All | Vox (1) | 20.39 | 28.48 | 19.67 | 17.8 | 1.213 | 1.164 |
| Mac | All | Vox (8) | 17.28 | 21.23 | 21.53 | 21.2 | 1.129 | 1.325 |
| Linux VM | 1 in 64 | Sequential | 9.55 | 38.05 | 37.90 | 18.1 | 1.000 | 1.000 |
| Linux VM | 1 in 64 | Vox (1) | 9.08 | 48.25 | 48.24 | 19.8 | 1.266 | 1.259 |
| Linux VM | 1 in 64 | Vox (8) | 22.21 | 56.42 | 55.60 | 23.1 | 1.236 | 1.381 |
| Linux VM | All | Sequential | 11.26 | 47.87 | 48.27 | 18.0 | 1.000 | 1.000 |
| Linux VM | All | Vox (1) | 18.00 | 45.42 | 44.86 | 19.9 | 0.973 | 0.970 |
| Linux VM | All | Vox (8) | 34.47 | 58.57 | 52.86 | 23.6 | 1.266 | 1.356 |

The median of paired ratios can differ from the ratio of medians.
For example the Mac’s all-public eight-domain median was a little
lower than the sequential median. Comparing runs in the same
round gave 1.129 times the sequential time.

The development Mac and its Linux VM shared a busy machine.
The two builds of the benchmark were byte-identical on each
host. The sparse Linux comparison of eight domains to sequential
took 1.308 times the sequential time in the first series and
1.080 in the repeat. Repeating the sequential Linux command
itself gave a median paired time ratio of 1.331. There is too
much variation to predict an exact latency penalty.

Starting at a frozen sparse array, the paired eight-domain to
one-domain time ratio on the Mac was 0.303 in one series and
0.888 in the other. On the VM those ratios were 3.882 and
5.297. The [collector experiment](README.md) used a different
baseline and 131,072 rows. Use its results to compare two
implementations of the collector. Use this experiment to choose
between two ways to run a vault read.

## What ran

A public reader asks the in-memory store for the first eight
matches for “Espresso” in one profile. All 8,192 records contain
the word. On the sparse input only positions 0, 64, 128 and so on
are public. The other notes have the internal label. On the second
input every note is public. Both inputs have enough matches to
fill the request.

We start with two real writes through a keeper capability. The
fixture uses the store’s persistence format to supply deterministic
identifiers and observation and validity times for the records.
A preliminary run with a stream of live writes failed the rank
check during warm-up. It contributed no timings. Six more runs
with live writes all kept the requested order. The cause of the
first change is unresolved. Each measured
process checks **every ID and public flag** against its expected
rank, the unbounded request at the store, and a second identical
ranking. The expected public IDs come directly from the stride.

| Operation | What the timed batch does | Reads per batch |
| --- | --- | ---: |
| `full` | Authorize, query the in-memory store, select, disclose, audit and compare the complete reply | 8 |
| `ranked` | Run the same vault read with the authorized ranking supplied by a fixed store | 32 |
| `store` | Run the captured store query, including the text test and sort | 8 |
| `freeze` | Compute the five visibility facts and build an immutable array of metadata | 32 |
| `search` | Select from that array and check every returned ID | 128 |

Use `full` to compare applications. The last three rows isolate
work with different lifetimes and collection costs. Adding their
elapsed times would give a misleading estimate of a complete read.

Each batch runs in a fresh process. The timer starts after setup,
validation and a major collection. A Vox batch opens one pool,
shares it for the batch and closes it. The plain vault uses its
ordinary sequential selector. The [timer](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml)
records elapsed time and process CPU time. Peak resident memory
covers the entire process. A separate process profiles one request
at a time with Memprof, including pool creation and shutdown.
Repeated reads can amortize the pool allocation.

For each density, we rotate the three vaults through all six
orders after one warm-up round. We alternate the two search
orders. Each recording includes 140 timed batches and
140 separate allocation measurements. We did the full experiment
twice per host. That gives 12 measured batches per case on each
host, plus two warm-ups. CPU and elapsed times are divided by
the batch size. Paired ratios divide two times from the same
round before taking the median.

[Mac](../0.3.0/macos-vault.json) · [Mac repeat](../0.3.0/macos-vault-repeat.json) · [Linux](../0.3.0/linux-vault.json) · [Linux repeat](../0.3.0/linux-vault-repeat.json)

## Reproduce the experiment

Use the [Vox development switch](../../GUIDE.md#build-and-run-vox)
and [TypeSec's system dependencies](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/README.md).
The experiment links the public libraries. Install Aurox first.
Dune checks for it when building the optional `typesec.vox` library.
Use the checkout containing this experiment for the commands below.
The 0.3.0 tag predates this driver.

```sh
make vox-install
opam repository add typesec-releases 'git+https://github.com/querygraph/typesec.git#opam'
opam install typesec.1.1.0
ocamlfind query -format '%p %v' aurox typesec.memory typesec.vox
```

If the repository is already in your switch, update it with
`opam update typesec-releases`. If TypeSec was installed before
Aurox, run `opam reinstall typesec.1.1.0`. Check that the command
above finds `aurox 0.3.0` and both TypeSec libraries at 1.1.0.

Run on macOS or Linux with Python 3.10 or newer, `/usr/bin/time`
and at least eight available domains. The checks and native client
use no proof tools. Keep other work off the machine if possible.

```sh
export PYTHONPATH=vox
out=$(mktemp -d)
nice -n 15 python3 -B -u benchmarks/recall/vault.py "$out/one.json" --jobs 8 --rounds 6
nice -n 15 python3 -B -u benchmarks/recall/vault.py "$out/two.json" --jobs 8 --rounds 6
python3 -B benchmarks/recall/vault_sizes.py
```

To read the four [published runs](../0.3.0/) without a compiler or
an installed package, run the following from the same checkout.

```sh
for report in benchmarks/0.3.0/*-vault*.json
do
  PYTHONPATH=vox python3 -B benchmarks/recall/vault.py --check "$report"
done
PYTHONPATH=vox python3 -B benchmarks/recall/vault_results.py
```

The last command combines the paired trials from both recordings
on each host. The [release check](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/recall/verify_release.py) verifies the
two resulting tables against this page, along with the earlier
collector and proof experiments.

```sh
PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/verify_release.py
```

The [driver](vault.ml) uses the installed archives through
`ocamlfind`. The [runner](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/recall/vault.py) records the source, compiler,
executable and library hashes. It checks source identity, package
versions, sample order, batch size and positive counters before
summarizing a report. Hashes identify the inputs we recorded. To
check the behavior, repeat the experiment on your own system.
