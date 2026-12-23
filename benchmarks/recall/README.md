# Ordered search over 131,072 rows

[Results for every case](RESULTS.md) · [Analysis and limitations](../../VOX_BENCHMARKS.md#v6-ordered-search) · [Programs and sample records](../0.3.0/)

For a complete read through the public TypeSec vault, including
the store query and conversion of metadata, see
[The cost of an authorized search](VAULT.md).

At eight jobs and a grain of 512, the bounded collector used 8.6%
of the previous time on sparse data on the Mac and 17.3% on the
Linux VM. Both searches requested the first eight visible rows.
With only one row per range, the new version was slightly slower.
The results include these cases and repeats with identical commands.

## Compare the two collectors

The question for V6 is how much of the input needs to survive
until the workers finish. [Vox 0.2.0](https://github.com/querygraph/vox/releases/tag/v0.2.0)
allocates a slot and an outcome per candidate. [The current collector](../../aurox/ordered.ml)
keeps at most the first *k* hits in each range for a request of *k*.
A full range can still report a later error.

[The comparison](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/recall/ranges.py) uses Git to read the release library
at `3704fef7d892e11decccb1a165d019f9a7040caa`. It builds the same
[driver](driver.ml) and the same TypeSec callback twice with OxCaml
and Dune in release mode. The ranking, independent answer and a
major collection precede the timer. One process creates a pool,
searches sixteen times, compares **every ID** with the reference
on each pass, prints the checked length and closes the pool.
Peak memory and instructions cover the whole process. Memprof
runs in a separate process for one query.

| Grain | Limit | Purpose |
| ---: | ---: | --- |
| 1 | 8 | One initializer slot per row on multiple domains |
| 2 | 8 | Smallest case that shares a slot across rows |
| 512 | 8 | 256 ranges and at most 2,048 stored hits |
| 513 | 0 | A short final range and no results to keep |
| 512 | `max_int` | Return all 2,048 or 65,536 matches |

The two rankings are described below. One domain builds a list
directly at every grain. An arbitrary callback can fail. [The
separate tests](../../aurox/ordered_test.ml) count calls even after
the first failure, check which one wins and reuse the pool.

### Run the experiments

Use an ordinary Git clone that contains the reference commit, the
[development switch](../../GUIDE.md#build-and-run-vox) and
`/usr/bin/time`. Run each command at the Vox root. Keep the machines
free of other benchmarks and builds.

```sh
make vox-bench-ranges JOBS=8 ROUNDS=12 VOX_RUNS=16
make vox-bench-recall JOBS=8 ROUNDS=12 VOX_RUNS=16
```

The first compares libraries. Its progress lines call the reference
`plain` and the new version `observed`. The second compares the
direct predicate with the tables in one executable, in that order.
Each prints an `Experiment` directory. Set
`ranges` and `policy` to those two paths respectively. Use the
original executables for the following controls.

```sh
export PYTHONPATH=vox:benchmarks
python3 -B benchmarks/recall/retest.py thin "$ranges"
python3 -B benchmarks/recall/retest.py noise "$ranges"
python3 -B benchmarks/recall/retest.py policy "$policy"
# On the original Mac, check instruction variability at the largest job count.
python3 -B benchmarks/recall/two_rows.py "$ranges"
```

The first repeats grains one and two for 24 pairs. The second uses
the same bounded executable on both sides at grain one. The third
lengthens each policy trial to 64 searches. Each report includes
a digest of the original, the executable hashes, all samples and
a fresh calculation of the paired statistics. One warmup pair
per case is excluded. Order alternates in every subsequent round.

After seeing a wide spread in the 36-job instruction counts at
grain two, we repeated that comparison between two controls. The
first uses the same 0.2.0 command on both sides. The last uses
the same current command on both sides.

## Reproduce the cost of the extra proofs

The [proof measurements](PROOFS.md) isolate AnTT elaboration and
kernel replay. They omit OxCaml compilation, inspection and negative
tests. An extra theorem changes verification time without making the
native query execute a proof.

In a full clone, configure the [proof tools](../../vox/README.md#tools)
and run `make vox-release JOBS=8` separately at
[V6](https://github.com/querygraph/vox/tree/cfbcef499f2a88eca7baad7575591bea4a7eff04)
and [V7](https://github.com/querygraph/vox/tree/7cca2ec563f3c54c6591aac16958098dcade1ff2).
After each run, from that checkout use the following commands. For
the V7 run set `version=v7`. Start with a new results directory and keep the
two programs together.

```sh
version=v6
results="$HOME/vox-proof-trials"
mkdir -p "$results"
release=_build/verified_oxcaml/releases
key=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["directory"])' "$release/latest.json")
tar -xOzf "$release/$key/vox-0.3.0-proofs.tar.gz" \
  vox-0.3.0-proofs/vox/applications/Lib.antt > "$results/$version.antt"
```

From the current repository root on x86-64 Linux with GNU time
and Python 3.10 or newer, set `RATTLE`, `ANTT` and `ANTT_CORE` to
absolute paths to the Git clone and both binaries. The runner
checks the program hashes and takes the standard library from the
pinned Rattle revision. Each measurement starts in a new directory
with a fresh cache. The runner leaves existing reports intact.

```sh
runner="$PWD/benchmarks/recall/proof_cost.py"
cd "$HOME/vox-proof-trials"
python3 -B "$runner" cost.json --v6 v6.antt --v7 v7.antt
python3 -B "$runner" repeat.json --v6 v6.antt --v7 v7.antt
python3 -B "$runner" noise.json --control --v7 v7.antt
```

To inspect a recording without running a compiler, give the runner
the path to the JSON file as its only argument. From the Vox root
you can regenerate the three published tables and check their inputs.

```sh
python3 -B benchmarks/recall/proof_results.py
PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/verify_release.py
```

## What does the policy cost?


One executable runs the [pinned TypeSec policy](../../examples/typesec/verified.ml)
and a [direct predicate](../../examples/typesec/test_recall.ml).
Both use the same reusable worker pool, grain 512, a limit of eight
and the same ordered collector. Each process searches 131,072
synthetic rows sixteen times. The same seed permutes the 128 possible
combinations of five facts and four levels in every block, with a
new permutation for each block. The clearance is Internal.

- **Mixed** visits every combination once per block. Two rows pass.
  The first eight visible indices are 71, 113, 142, 179, 321, 327,
  401 and 467.
- **Clearance** keeps the same levels and sets all five facts to
  passing values. Every candidate reaches the disclosure table.
  Half pass. The first eight are 0, 1, 2, 6, 9, 15, 17 and 18.

Before timing, the [driver](driver.ml) checks every decision against
the predicate and computes both reference prefixes sequentially.
Each trial must print exactly the expected IDs on every iteration.
Each pair uses fresh processes, alternates order and excludes the
first pair from the statistics. The timer starts after creating
the input. It includes starting and closing the pool, making all
decisions, gathering the prefix and printing eight IDs per search.

### Vox 0.2.0 on the development Mac

Each timing column shows minimum / median milliseconds for all sixteen
queries. Time and Ins. give the median table / predicate ratio of
paired elapsed times and process instruction counts respectively.
RSS gives median peak MiB for the predicate / tables. Alloc. gives
median KiB for one separately profiled query with pool startup.
Equal allocation medians share a column. The machine has 18 cores
and 36 hardware threads and was running other work.

| Pairs | Jobs | Facts | Predicate | Tables | Time | Ins. | RSS | Alloc. |
| ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | 1 | mixed | 97.2 / 104.0 | 99.3 / 102.1 | 1.009 | 1.034 | 37.7 / 37.6 | 1057.0 |
| 12 | 1 | clearance | 140.7 / 157.8 | 154.2 / 170.6 | 1.125 | 1.042 | 41.3 / 40.9 | 2049.0 |
| 12 | 8 | mixed | 124.9 / 137.3 | 121.2 / 149.1 | 0.982 | 1.019 | 69.4 / 70.4 | 4134.4 |
| 12 | 8 | clearance | 163.1 / 185.6 | 163.4 / 176.6 | 0.951 | 1.016 | 64.7 / 65.5 | 5126.4 |
| 12 | 36 | mixed | 132.0 / 160.9 | 131.5 / 154.0 | 0.993 | 0.932 | 75.5 / 76.6 | 4156.1 |
| 12 | 36 | clearance | 181.5 / 255.2 | 196.8 / 270.1 | 1.112 | 1.222 | 71.2 / 71.0 | 5148.1 |
| 24 | 1 | mixed | 116.9 / 123.6 | 116.3 / 126.2 | 1.007 | 1.034 | 37.6 / 37.6 | 1057.0 |
| 24 | 1 | clearance | 137.8 / 154.4 | 152.7 / 186.6 | 1.098 | 1.041 | 41.4 / 40.5 | 2049.0 |
| 24 | 8 | mixed | 118.5 / 134.0 | 109.3 / 132.6 | 0.980 | 1.014 | 70.7 / 70.6 | 4134.4 |
| 24 | 8 | clearance | 146.1 / 164.7 | 144.8 / 165.6 | 0.976 | 1.016 | 65.8 / 65.5 | 5126.4 |
| 24 | 36 | mixed | 128.6 / 168.6 | 127.4 / 166.5 | 1.093 | 0.899 | 76.5 / 76.8 | 4156.1 |
| 24 | 36 | clearance | 171.9 / 263.4 | 172.2 / 275.8 | 0.977 | 0.951 | 70.1 / 69.8 | 5148.1 |

On one domain the mixed workload stayed near parity. When every
row reached clearance, tables took 12.5% longer in the original run
and 9.8% longer on repeat. At eight jobs both comparisons stayed
within 5% of parity. At 36 jobs both moved by ten percentage points
or more between runs. That variation makes a claim of a win at the
largest worker count unwarranted.

The two implementations allocated the same amount at each job
count. Going from one to eight jobs added about 3 MiB per query,
even when very few rows passed. [Parallel.init](../../lib/parallel.ml)
stores an outcome for every input before building the result array.
At 131,072 rows, a word per slot plus a two-word outcome is 3 MiB
on this machine. The collector needs only eight answers. The V6
comparison above tests what happens when we change that layout.

### Reproduce the Vox 0.2.0 measurements

Use a separate checkout of [the tag](https://github.com/querygraph/vox/tree/v0.2.0).
Its [harness](https://github.com/querygraph/vox/blob/v0.2.0/benchmarks/recall/measure.py) builds a private Dune project. It uses
the predicate and list oracle from the actual test and the timing
and Memprof functions from [the native driver](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml).
The two commands in one run use the same executable. The report
records its hash along with the sources, machine, job caps, answers,
all raw observations and summaries. No live records are needed.

```sh
make vox-bench-recall JOBS=8 ROUNDS=12 VOX_RUNS=16
make vox-bench-recall JOBS=8 ROUNDS=24 VOX_RUNS=16
```

Each run prints its own directory with a `report.json`. To check
the archived [first run](../0.2.0/macos-recall.json) and
[repeat](../0.2.0/macos-recall-repeat.json) offline, use

```sh
for f in benchmarks/0.2.0/macos-recall*.json; do
  PYTHONPATH=vox:benchmarks python3 -B benchmarks/recall/measure.py --verify "$f"
done
```
