# Where the histogram spends time

[The release comparisons](RESULTS.md) measure the original loop,
the grouped loop and reuse of the same workers across calls. The
experiments below explain why we chose to expose pool lifetime.

Reusing one pool over sixteen passes helped most at 36 domains.
The direct version starts fresh workers for every pass. At 36 domains
only 17.5 domains per pass on the median balanced run received any
work. The pool averaged 35.6.

## Original 0.1.0 library

Intel Xeon W-2191B, macOS, 18 physical cores, 36 logical processors,
a shared host. Both programs read the same 16 MiB file once, count
256 ranges per pass and print every bin. Balanced input permutes all
byte values equally. Hot input consists entirely of the byte 115.
Times include reading, sixteen passes, output, final flush and worker
shutdown. Each column gives minimum / median milliseconds, with no
per-callback probes. Ratios are medians of the within-round ratios.
The last column also includes launching the process.

| Input | Domains | Fresh | Reuse | Reuse / fresh | Whole process |
| --- | ---: | ---: | ---: | ---: | ---: |
| Balanced | 1 | 454 / 560 | 354 / 494 | 0.851 | 0.859 |
| Balanced | 8 | 110 / 124 | 73 / 90 | 0.719 | 0.749 |
| Balanced | 36 | 129 / 168 | 52 / 56 | 0.386 | 0.450 |
| Hot | 1 | 563 / 613 | 552 / 618 | 0.985 | 0.990 |
| Hot | 8 | 124 / 127 | 101 / 106 | 0.818 | 0.857 |
| Hot | 36 | 160 / 168 | 61 / 62 | 0.370 | 0.449 |

A single domain never spawns workers. Under concurrent load the
balanced fresh time varied from 454 to 1,024 ms. A [longer repeat](../0.2.0/phases-one.json)
with eight passes and sixteen pairs gave ratios of 0.948 and 0.988.
We draw no conclusion about reuse at one domain.

### Library adapter

We then replaced the experimental pool adapter with the checked
`Histogram.count_with_pool` and kept the original counting loop.
In [eight more rounds](../0.2.0/phases-api.json) the elapsed ratios
for balanced and hot inputs were 0.847 and 0.831 at eight domains,
0.347 and 0.389 at 36. The one-domain ratios moved to 1.082 and
1.059. A single pass can keep using `Histogram.Fresh.count`.

## Intervals

For balanced input the instrumented medians in ms were

| Domains | Workers | Read | To first start | Callback window | After last stop | Probes | Reduce | Print + flush | Other |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 8 | Fresh | 17.6 | 2.6 | 92.1 | 2.1 | 0.6 | 5.4 | 2.1 | 0.0 |
| 8 | Reuse | 17.6 | 2.1 | 61.7 | 0.9 | 0.7 | 5.0 | 2.5 | 1.0 |
| 36 | Fresh | 16.7 | 2.3 | 76.8 | 59.1 | 0.7 | 5.5 | 2.0 | 0.0 |
| 36 | Reuse | 16.6 | 8.3 | 21.4 | 0.8 | 0.6 | 3.9 | 2.1 | 5.9 |

The window runs from the first start of counting to the last finish
on each pass. It overlaps worker startup on the fresh path and
includes any descheduling of workers. The next interval includes
joining or waiting for the batch and gathering its values. Other
includes closing the persistent pool once. The probes column measures
the coordinator reading timestamps. Workers also do a little extra
work in the measured window. Medians need not add to a measured total.
The [samples](../0.2.0/phases.json) give nanoseconds per process and
the sum of participating domain counts across passes. Summed callback
durations (`effort`) can exceed elapsed time.

## Replay

Run the driver from the repository root at the [measurement
checkpoint](https://github.com/querygraph/vox/tree/76ebc02) for the original library.
It builds a private copy and
checks each pass against Python’s independent byte counts. After one
warmup it alternates the two commands within each pair and rotates
which pair runs first. The report is in `_build/verified_oxcaml/phases.json`.
Each run also keeps its own directory.

```sh
make vox-phases JOBS=8 ROUNDS=8 VOX_RUNS=16
LEANOX_MAX_DOMAINS=1 make vox-phases JOBS=8 ROUNDS=16 VOX_RUNS=8
PYTHONPATH=vox python3 -B benchmarks/histogram/verify.py
```

The last command rechecks the archived baseline against the 0.1.0
source and input fingerprints, trial order, clock sums, worker bounds
and all recorded statistics. No compiler or machine counters are
needed for this step.

## Paired applications

Run `make vox-bench JOBS=8 ROUNDS=6 VOX_RUNS=16` in separate checkouts
of the 0.1.0 tag and the grouped loop on the same host. Keep the two
printed runtime directories. In the newer checkout run

```sh
PYTHONPATH=vox:tools python3 -B benchmarks/histogram/race.py \
  /path/to/old-runtime /path/to/new-runtime --rounds 12
```

The driver checks the host, inputs, binaries, original library hashes
and harness, then builds a third application that changes only pool
lifetime. The library objects must match the fresh version byte for
byte. The `race.json` file in the second directory pairs original,
fresh and pooled counts. A seeded binary-valued file stresses inputs
with unpredictable runs of two values. Timing an extra process per
side captures the full application against C++ and, on Linux with
`VOX_RATTLE_HISTOGRAM` set for both runs, Rattle. Allocation samples
measure one separately profiled pass, including pool startup.

To reproduce the noise controls, set `new` to the second runtime
directory. For the Linux application repeat, keep the same Rattle
binary and eight-CPU budget.

```sh
PYTHONPATH=vox python3 -B tools/vox_repeat.py "$new" --rounds 12
PYTHONPATH=vox python3 -B tools/vox_repeat.py "$new" --same-binary --rounds 24
make vox-bench-apps JOBS=8 ROUNDS=12 VOX_RUNS=16
```

The first repeat selects native pairs more than 7.5% from parity.
The second tests any remaining outliers with identical commands.
The last command rebuilds the complete applications and retests
both original inputs. See [how to use an existing Rattle compiler](https://github.com/querygraph/vox/tree/v0.7.2/vox/bench/rattle).

From this checkout, verify the [published samples](../0.2.0/)
without building either compiler.

```sh
PYTHONPATH=vox python3 -B benchmarks/verify.py
PYTHONPATH=vox python3 -B benchmarks/histogram/verify.py
PYTHONPATH=vox:tools python3 -B benchmarks/verify_runtime.py
```

The last command checks both report digests against the paired
samples, the source changes, binary identities, driver edit, input
seed, warmup, order and statistics. It checks the consistency of
the records. For independent measurements run the drivers again.
