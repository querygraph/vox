# Measuring Vox

## The first prover decision

Use AnTT for new library proofs and keep the Lean arithmetic check.
In six paired rounds on eight CPUs, AnTT took between 16% and 27%
of Lean’s time after a private proof edit. A clean build on those
CPUs had no consistent winner. At one CPU, Lean won every cold run.
These conclusions apply to the command lines and proof obligations
below.

Both systems start with the native compiler’s representation of
[the same two functions](lib/parallel.ml). We check the number of
chunks and each chunk’s bounds. Lean also connects them to its
partition proof. AnTT runs both its new and its proved kernel. Each
trial must pass the same [public type and trust checks](vox/policy.py)
as its release counterpart. The [raw report](benchmarks/0.1.0/provers.json)
includes warmups, proof and executable digests, CPU times, peak memory
and independent replay times. In that file A is Lean and B is AnTT.

### Elapsed seconds

Each time column gives minimum / median over six measured runs. The
ratio is the median of AnTT time divided by Lean time within each
round. Rounding happens last.

| CPUs | Change | Lean | AnTT | Ratio |
| ---: | --- | ---: | ---: | ---: |
| 1 | Original | 4.714 / 6.358 | 7.545 / 8.823 | 1.496 |
| 1 | Clean | 4.897 / 5.748 | 7.703 / 8.520 | 1.480 |
| 1 | Unchanged | 4.997 / 6.333 | 1.241 / 1.817 | 0.269 |
| 1 | Body | 4.749 / 5.271 | 1.687 / 1.854 | 0.352 |
| 1 | Interface | 4.559 / 5.849 | 1.414 / 1.675 | 0.297 |
| 8 | Original | 4.018 / 4.641 | 4.015 / 4.834 | 1.002 |
| 8 | Clean | 3.790 / 4.340 | 3.801 / 4.542 | 1.050 |
| 8 | Unchanged | 4.251 / 4.493 | 0.657 / 0.762 | 0.163 |
| 8 | Body | 3.833 / 4.250 | 0.774 / 0.817 | 0.193 |
| 8 | Interface | 3.891 / 4.525 | 0.846 / 0.974 | 0.208 |

The eight-CPU original ratios ranged from 0.84 to 1.41. The host
also ran other work. More cores than the guest’s eight would need
a separate experiment. Median peak resident size at eight CPUs
was 379 MiB for Lean and 125 MiB for AnTT on the original program.
For the body edit those figures were 378 and 56 MiB. Peak size is
the larger process peak across the two commands. Hardware instruction
counters were unavailable in the guest.

### What changes on each run

1. **Original** starts with a fresh proof directory and the unmodified
   generated module. There are 18 AnTT declarations and 11 source
   theorems in the combined Lean file.
2. **Clean** starts fresh again. One internal helper holds the proof
   of `count_ok`. Its client has the reviewed public type. All 19
   AnTT declarations are elaborated.
3. **Unchanged** repeats the two direct commands with identical inputs.
   AnTT reuses the frontend result for all 19 declarations.
4. **Body** inserts an extra transitivity step with reflexivity inside
   the helper. AnTT elaborates one declaration.
5. **Interface** exchanges two independent hypotheses of the helper,
   then updates its caller. AnTT elaborates two declarations.

Lean re-elaborates one module with 12 source theorems on each of
steps 2–5. This measures the direct CLI with `leanchecker -v Vox`.
Lake's unchanged build and a long-lived editor server can skip work.
AnTT uses its normal frontend cache for steps 3–5. Both kernels still
check the entire cache on every run, 3,656 items in step 1 and 3,659
in each subsequent step. The release gate always starts fresh.

The arithmetic [AnTT template](vox/check.antt.in) has 128 lines. The
[Lean template](vox/check.lean.in) has 120 lines plus the existing
81-line [scheduler proof](proofs/Scheduler.lean). These are physical
lines including blanks, imports, model definitions and audits.
Neither path requires editing generated terms. The [scripted edits](vox/bench/edits.py)
change one proof body and then two sites for the interface on each
side. No manual step was needed in a trial. We have no comparable
measurement of the original proof authors’ time.

### Reproduce the comparison

Follow [the setup instructions](vox/README.md). Provide both provers
on the same x86-64 Linux system with `cc` and `taskset`. Add
`VOX_LEAN_BIN` if the guest’s pinned Lean binaries are outside its
default path. Run from the Vox checkout.

```sh
make vox-compare JOBS=8 ROUNDS=6
```

The [runner](vox/bench/provers.sh) pins each process to the first
one or eight available CPUs. For each CPU count it warms up once,
then alternates which prover goes first. Time includes process
startup, elaboration and independent kernel checking. File transfer,
source generation, the negative controls and staging are outside the
clock. A clean run empties the proof directory. OS pages can still
be warm. We used an x86-64 Colima guest on an Intel Xeon W-2191B,
Linux 6.8.0-117-generic, 8 vCPUs and 47 GiB of RAM. The report pins
Lean 4.37.0, Rattle 3237c149 and the generated sources. The scheduler
and proof sources were from [ac898a5](https://github.com/querygraph/vox/tree/ac898a5).

## Comparing native builds

Run from the same checkout used for verification. Install a C++17
compiler. On Linux also install GNU time and binutils. macOS uses
`/usr/bin/time -l` and `otool`. The harness needs no proof binaries.

```sh
make vox-bench JOBS=8 ROUNDS=6 VOX_RUNS=16
```

Each cell has a warmup pair followed by the measured pairs in
alternating order. The domain counts are one, the requested number
and the runtime's recommended maximum, subject to CPU affinity and
`LEANOX_MAX_DOMAINS`. Use `ROUNDS=1 VOX_RUNS=2` for a smoke test.
Results are in `_build/verified_oxcaml/runtime.json`. Each metric
has a minimum, median and median within-round ratio B/A. The
[harness](vox/bench/runtime.py) retains both clean builds and the
input files under the experiment directory printed at startup.

The native comparison sets A to an ordinary Dune release build and
B to the release built with native annotations and the inspector.
It checks identical code before timing. Each timed process runs
the same workload `VOX_RUNS` times. The workload clock starts after
reading the input. CPU seconds divided by elapsed seconds give the
average CPU use during the workload. Peak RSS and retired instructions
cover the whole process. The [allocation profile](ARCHITECTURE.md#runtime-controls)
is a separate single pass with the same input, after all timings for
that cell. Each pair of samples also has a matching pair of profiles.

The application comparison sets A to [C++](vox/bench/histogram.cpp)
or a supplied Rattle program and B to Vox. This clock covers the
entire process including reading a 16 MiB input once, starting and
joining workers for each repetition and writing every bin. The
C++ implementation divides the input among threads and uses four
independent arrays per leaf to break long chains of increments to
one address. Its results are tested against a sequential reference.
It has no proof. All comparisons use a fixed balanced permutation and
a second file containing only the same byte. Their hashes travel
with the report.
