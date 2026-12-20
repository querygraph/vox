# The cost of first matches

**Keep the published default.** For a read-heavy service, try
the ranked store. For independent questions about the same view,
first see whether the caller can safely share a prefix. If deadlines
rule that out, sharing the projection can be worthwhile. Choose the
number of workers on the actual deployment.

The [experiment](README.md) ran 12 interleaved rounds of 132 cases
on each of macOS and an eight-vCPU Linux guest. The two systems
share a Xeon W-2191B. Runs were sequential. Both used OxCaml
5.4.0+ox. All 3,168 timed processes and 198 separate allocation
profiles checked their answers. The data is synthetic. All records
and their indexes fit in memory.

[Mac CSV](data/macos.csv) · [Linux CSV](data/linux.csv) ·
[Mac observations](data/macos.json.gz) · [Linux observations](data/linux.json.gz)

## Ask for eight hits

Median milliseconds per complete authorized read, including the
reply comparison. Plain is TypeSec 1.1.0. Released uses its Vox
adapter and Aurox 0.3.0, first inline and then with a standing pool.
First changes the selector. Ranked also changes how the store
maintains order. The last two columns use one domain. A cold
operation includes an update immediately before the read.

| Host | Read | Plain | Released | Pool 8 | First | Ranked |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | read-dense | 6.14 | 7.37 | 7.14 | 5.61 | 1.32 |
| Mac | read-sparse | 6.07 | 7.23 | 7.18 | 5.38 | 1.38 |
| Mac | read-hidden | 6.02 | 7.34 | 7.21 | 5.95 | 1.72 |
| Mac | cold-sparse | 6.06 | 7.26 | 7.15 | 5.40 | 1.40 |
| Mac | cold-miss | 2.78 | 2.71 | 2.68 | 2.70 | 2.33 |
| Linux | read-dense | 7.65 | 9.07 | 14.18 | 6.70 | 1.74 |
| Linux | read-sparse | 7.52 | 9.12 | 13.22 | 6.72 | 1.80 |
| Linux | read-hidden | 7.35 | 9.02 | 12.55 | 7.28 | 2.23 |
| Linux | cold-sparse | 7.49 | 8.66 | 11.60 | 6.71 | 1.80 |
| Linux | cold-miss | 3.93 | 3.84 | 3.83 | 4.02 | 3.18 |

In sparse data the first eight hits occur within 897 rows. Direct
stopping saves about a tenth of elapsed time against Plain on both
systems. It does little for a hidden-only list that must be read to
the end. Maintaining order on update is the larger improvement. A
miss still tests all records against the query.

## Can a group beat serial reuse?

Median milliseconds for the **whole group**. Direct runs a serial
decision for each authorized request on one physical ranking.
Reuse can shorten an earlier answer at the same clearance and
without deadlines, an unusually good fit for these decreasing
limits. Every request still goes through the vault. The remaining
columns use the grouped coordinator.

| Host | Group | Direct | Reuse | Inline | Pool 2 | Pool 4 | Pool 8 | Fresh 8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | dense-16 | 1.38 | 1.47 | 1.91 | 1.94 | 2.05 | 2.12 | 4.09 |
| Mac | sparse-16 | 2.20 | 1.74 | 2.21 | 2.17 | 2.25 | 2.35 | 4.42 |
| Mac | expired-16 | 9.90 | 10.16 | 3.50 | 2.95 | 2.73 | 2.67 | 4.12 |
| Mac | hidden-64 | 25.02 | 1.94 | 7.55 | 4.70 | 3.47 | 2.88 | 4.22 |
| Linux | dense-16 | 2.08 | 2.23 | 2.77 | 3.47 | 3.80 | 5.47 | 13.41 |
| Linux | sparse-16 | 3.21 | 2.57 | 3.00 | 3.37 | 3.90 | 7.00 | 12.25 |
| Linux | expired-16 | 12.31 | 12.25 | 4.60 | 4.68 | 5.61 | 6.96 | 14.33 |
| Linux | hidden-64 | 31.74 | 3.89 | 10.24 | 8.59 | 8.53 | 9.67 | 24.82 |

An expired group of 16 is the strongest case for projecting facts
together. On macOS eight pooled domains improve on a grouped inline
reader. On this Linux guest inline does better. Hidden-only groups
get faster with workers in both environments, but a serial reader
can reuse an empty prefix here. With dense public data the direct
reader finds what it needs before the others prepare the whole list.

The next comparison starts **after** preparation and reports
median milliseconds per group. Direct and Inline both use one
domain. On the Mac the hidden selector drops from 4.05 to 0.63 ms
with the pool. In the complete read it drops from 7.55 to 2.88 ms.
A microbenchmark of this selector alone would miss the value of
a cached result and the cost of preparing it.

| Host | Batch | Direct | Inline | Pool 2 | Pool 4 | Pool 8 | Fresh 8 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | sparse-16 | 0.10 | 0.12 | 0.08 | 0.06 | 0.07 | 0.57 |
| Mac | hidden-64 | 3.32 | 4.05 | 2.25 | 1.14 | 0.63 | 1.06 |
| Linux | sparse-16 | 0.15 | 0.16 | 0.19 | 0.29 | 0.39 | 6.51 |
| Linux | hidden-64 | 3.87 | 4.69 | 2.92 | 3.05 | 2.72 | 13.51 |

## CPU, memory and tails

The first four entries per host are single sparse reads. Released
uses a pool of eight. The last two are batches of 16 expired
requests, with Group using a pool of eight. Elapsed, CPU and
p99 latency are milliseconds. KiB is a separate allocation profile
and MiB is median peak RSS. The last two columns are same-round
ratios against Plain for singles and Reuse for batches. Retired
instructions include the whole process. Linux supplied no
instruction counter.

| Host | Read | Min and median | CPU | p99 | KiB | MiB | Time | Instr. |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | Plain | 5.39 / 6.07 | 6.07 | 7.20 | 3976 | 15.9 | 1.000 | 1.000 |
| Mac | Released | 6.60 / 7.18 | 9.10 | 8.92 | 5134 | 23.3 | 1.173 | 1.163 |
| Mac | First | 4.87 / 5.38 | 5.38 | 6.33 | 4071 | 15.1 | 0.892 | 0.948 |
| Mac | Ranked | 1.28 / 1.38 | 1.38 | 1.82 | 1191 | 15.0 | 0.231 | 0.693 |
| Mac | Reuse ×16 | 9.52 / 10.16 | 10.15 | 10.91 | 15471 | 16.1 | 1.000 | 1.000 |
| Mac | Group ×16 | 2.59 / 2.67 | 4.46 | 3.12 | 2367 | 17.0 | 0.266 | 0.986 |
| Linux | Plain | 6.41 / 7.52 | 7.52 | 9.00 | 3976 | 18.4 | 1.000 | — |
| Linux | Released | 8.37 / 13.22 | 12.18 | 25.16 | 5134 | 24.9 | 1.716 | — |
| Linux | First | 5.75 / 6.72 | 6.72 | 8.79 | 4071 | 17.8 | 0.898 | — |
| Linux | Ranked | 1.62 / 1.80 | 1.80 | 2.47 | 1191 | 17.6 | 0.243 | — |
| Linux | Reuse ×16 | 11.33 / 12.25 | 12.22 | 13.50 | 15471 | 18.6 | 1.000 | — |
| Linux | Group ×16 | 3.99 / 6.96 | 6.02 | 19.51 | 2367 | 19.2 | 0.563 | — |

The Linux group at eight has a lower median than Reuse, but its
p99 is worse. Each batch tail here is the nearest rank from just
48 observations, so p99 is the maximum. See the raw samples
before using the tails for a latency commitment.

## What does the writer pay?

Minimum and median milliseconds for a block of 1,024 consecutive
updates, median CPU milliseconds per block, observed bytes per
update, peak MiB and paired elapsed ratio against Plain.

| Host | Store | Min and median | CPU | Bytes | MiB | Time |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | plain | 0.15 / 0.16 | 0.158 | 32.6 | 14.6 | 1.000 |
| Mac | ranked | 1.09 / 1.25 | 1.249 | 1912.6 | 14.9 | 7.773 |
| Linux | plain | 0.20 / 0.22 | 0.218 | 32.6 | 17.1 | 1.000 |
| Linux | ranked | 1.51 / 1.62 | 1.618 | 1912.6 | 17.5 | 7.496 |

The persistent store allocates paths in two maps and publishes
them together. The hot-row update is about 7.5–7.8 times as
expensive on these runs. At the same time, the one-reader sparse
case drops from 6.07 to 1.38 ms on macOS and 7.52 to 1.80 ms on
Linux. The tradeoff depends on request mix and the store.

With a single paced writer and the remaining domains reading,
look at the p99 duration of an entire 512-update burst in
milliseconds, total reader throughput and reader p99 in
milliseconds. The writer sleeps between bursts. The latency
counter excludes those sleeps.

| Host | Domains | Plain p99 | Reads per s | Read p99 | Ranked p99 | Reads per s | Read p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | 1 | 0.10 | — | — | 0.78 | — | — |
| Mac | 2 | 0.50 | 157 | 8.71 | 1.19 | 687 | 2.16 |
| Mac | 4 | 1.07 | 446 | 10.15 | 1.37 | 1966 | 2.37 |
| Mac | 8 | 1.77 | 996 | 11.66 | 1.73 | 4400 | 2.77 |
| Linux | 1 | 0.22 | — | — | 1.02 | — | — |
| Linux | 2 | 0.80 | 122 | 16.02 | 2.37 | 490 | 5.92 |
| Linux | 4 | 4.25 | 193 | 35.12 | 8.82 | 807 | 13.47 |
| Linux | 8 | 21.21 | 243 | 65.03 | 16.59 | 976 | 26.42 |

At seven competing readers the new store delivers roughly four
times as many complete reads per second as Plain. Writer tails
vary sharply, especially in the VM. At three readers on Linux
the ranked writer's p99 rises from 4.25 to 8.82 ms. These are
different loads at different achieved throughputs. They cannot
establish a universal writer bound.

The recordings also include isolated paced updates. The empty
timer's median and p99 were 0.057 and 0.112 microseconds on macOS,
8.312 and 75.152 microseconds in the VM. Timer overhead can exceed
a single write on Linux. We use sustained blocks and bursts above.
No timer overhead was subtracted.

## Sharing expiry work

The [projection](../../examples/typesec/vault/batch_vault.ml) first
asks whether the requests can agree on a single record. If a deadline
has already passed for everyone, every earlier deadline has also
passed. If it lies in the future for everyone, the same holds for
every later one. Both bounds belong to this particular group.
On disagreement, retain the full vector of per-reader facts.
Clock readings can run in any order.

A [native test](../../examples/typesec/vault/test_batch.ml) compared
12,393 projections with the individual TypeSec answers. The law
relies on the [TypeSec 1.1.0 retention comparison](https://github.com/querygraph/typesec/blob/v1.1.0/oxcaml/memory/record.ml)
and fixed non-clock inputs. AnTT checks the consumer of those
facts. Projection remains a separate trust boundary.

In a [paired experiment](data/retention.json), switch only this
code from the unconditional per-reader vector for rows with a
deadline (`trial4`, [41a5d63](https://github.com/querygraph/vox/commit/41a5d63ec592efaa82fbe5bed1202365b4cc5603))
to bounds checked once per group (`trial5`). Use 16 requests.
Round zero supplies a separate allocation measurement. For rounds
1–12, each time covers five expired batches or 30 sparse batches.
Times below are minimum / median milliseconds for a batch, with
paired ratios of time, CPU, peak RSS and retired instructions.

| Host | Data | Domains | Before | After | Wall | CPU | Peak | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | Expired | 1 | 28.15 / 29.47 | 3.32 / 3.45 | .116 | .116 | .458 | .518 |
| Mac | Expired | 8 | 24.89 / 25.16 | 2.52 / 2.62 | .104 | .131 | .345 | .539 |
| Linux | Expired | 1 | 32.72 / 35.95 | 4.38 / 4.64 | .132 | .131 | .497 | — |
| Linux | Expired | 8 | 50.61 / 54.18 | 6.16 / 10.10 | .182 | .121 | .364 | — |
| Mac | Sparse | 1 | 2.35 / 2.44 | 2.37 / 2.45 | 1.009 | 1.009 | 1.000 | .999 |
| Mac | Sparse | 8 | 2.64 / 2.72 | 2.66 / 2.72 | .999 | .986 | 1.008 | .995 |
| Linux | Sparse | 1 | 3.41 / 3.48 | 3.36 / 3.45 | .998 | .998 | 1.000 | — |
| Linux | Sparse | 8 | 4.96 / 5.98 | 5.62 / 6.40 | 1.068 | 1.030 | .989 | — |

On eight domains one expired group allocated 2,424,104 bytes
after the change, down from 17,299,896 on both platforms.
For sparse records without deadlines the two extra references
and closure cost 96 bytes per batch. A repeat of 20 longer
Linux pairs of 48 sparse batches (`linux-noise`) gave 5.51 / 6.22
and 4.77 / 6.19 ms at eight domains. The paired ratios were
0.988 wall and 0.961 CPU. The apparent slowdown did not recur.
The full matrix above uses the new projection.
