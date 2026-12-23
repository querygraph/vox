# Can 44 targets share one reader?

[The workbook](../../examples/workbook/) gathers 44 library
modules into one OxCaml project. Two callers use `wire.ml`.
[The project summary](../../GUIDE.md#which-functions-have-proofs)
tells us which functions have proofs.

Both drivers proved the same claims and produced the same
native objects. Sharing the reader and the parallel library
cut the median paired time for a fresh check by 17% on the
Mac and 13% on Linux. Both checks used eight jobs.

## What changed

We alternated the [original driver](https://github.com/querygraph/vox/commit/5f81268497879a3b15f4f0f9a440dd8bb47f8862)
with [the shared reader](https://github.com/querygraph/vox/commit/b75b5087249f080dedc52bffe8562cec8721fb17).
Each ran first in two of the four rounds. The reference rows
below are fresh runs in this experiment. The [previous
measurements](WORKBOOK.md) are independent.

The [benchmark](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/workbook_cost.py) runs each trial in a fresh
directory with eight jobs. Both hosts use OxCaml 5.4.0+ox
and Rattle `3237c149`. They ran separately.

| Operation | Change | What must happen |
| --- | --- | --- |
| cold | New proof directory | Check all 44 modules with both AnTT kernels. |
| repeat | No changes | Reuse all 44. |
| offline | Check stored evidence | Verify the project against the saved inputs. |
| edit | Append a comment to `wire.antt` | Rebuild only `wire.ml`, `fan.ml` and `lamp.ml`. |

A separate audit after the edit checks that the native
objects, link plan, checked statements, proof tools and
dependencies have the same identity as before. We compare
this identity across trials on each host. The compiler
targets differ between hosts. There is no timing of the
native greenhouse application here.

The two drivers differ on reuse, too. If every record is
already present, the original driver audits the 44 targets
on eight threads. The new driver audits them in order on one.
Both still identify the installed tools and check each entry.
A project with three misses uses up to three build workers
on either driver.

### What disappeared from a fresh check?

[Count the calls](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trace_workbook.py) on the Mac in separate
runs outside the timings. Each kernel pair checks one target
with both AnTT kernels. The count of preparation steps fell.
Every target still got a proof run of its own.

| Operation | Original | Shared |
| --- | ---: | ---: |
| Build a reader for the typed trees | 44 | 1 |
| Build the parallel library | 17 | 1 |
| Run the kernel pair | 44 | 44 |

A second, unchanged check needed zero calls in all three
rows. Both drivers produced the same evidence identity
as the timed runs on the Mac. The trace also checks
the published objects and claims offline.

## Four rounds per driver

Each cell gives the minimum and median. CPU is in seconds,
peak process memory in MiB and instructions in billions.
Wall time on Mac includes waiting for AnTT in Docker. The
Mac CPU and instruction counters exclude that service.
A dash marks a missing instruction counter.
Each ratio is the median of current divided by reference
in the same round. Smaller ratios mean lower costs.

### macOS

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 132.093 / 133.734 | 565.193 / 570.327 | 600.570 / 630.879 | 941.666 / 942.391 |
| cold | current | 105.795 / 111.717 | 272.317 / 281.685 | 496.410 / 523.398 | 915.558 / 917.496 |
| cold | ratio | 0.826 | 0.492 | 0.829 | 0.974 |
| repeat | reference | 4.236 / 4.288 | 8.314 / 8.463 | 201.320 / 208.383 | 43.296 / 43.318 |
| repeat | current | 3.915 / 4.302 | 4.695 / 5.074 | 121.207 / 158.455 | 38.451 / 38.550 |
| repeat | ratio | 0.990 | 0.592 | 0.737 | 0.890 |
| offline | reference | 3.207 / 3.221 | 3.198 / 3.212 | 68.004 / 71.695 | 28.206 / 28.224 |
| offline | current | 3.267 / 3.382 | 3.261 / 3.374 | 77.555 / 131.312 | 28.191 / 28.222 |
| offline | ratio | 1.052 | 1.052 | 1.597 | 1.000 |
| edit | reference | 13.730 / 13.772 | 36.841 / 37.599 | 336.484 / 349.715 | 99.590 / 99.784 |
| edit | current | 12.511 / 13.076 | 25.516 / 25.807 | 223.883 / 243.084 | 99.152 / 99.198 |
| edit | ratio | 0.944 | 0.689 | 0.709 | 0.994 |

### Linux

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 142.314 / 144.092 | 726.716 / 742.326 | 668.875 / 721.088 | — |
| cold | current | 118.361 / 125.960 | 451.395 / 471.741 | 485.012 / 502.570 | — |
| cold | ratio | 0.868 | 0.624 | 0.697 | — |
| repeat | reference | 21.432 / 22.217 | 40.073 / 41.525 | 149.414 / 154.322 | — |
| repeat | current | 5.354 / 5.395 | 6.671 / 6.725 | 121.598 / 121.973 | — |
| repeat | ratio | 0.244 | 0.163 | 0.793 | — |
| offline | reference | 4.237 / 4.281 | 4.235 / 4.279 | 46.000 / 47.037 | — |
| offline | current | 4.143 / 4.252 | 4.141 / 4.251 | 45.148 / 45.877 | — |
| offline | ratio | 0.993 | 0.993 | 0.985 | — |
| edit | reference | 20.675 / 20.977 | 54.747 / 55.687 | 305.508 / 329.902 | — |
| edit | current | 18.914 / 19.063 | 40.760 / 41.006 | 163.664 / 171.479 | — |
| edit | ratio | 0.906 | 0.735 | 0.534 | — |

The shared build finished first in all eight cold pairs.
The ratio of peak memory was 0.829 on Mac and 0.697 in the
guest. The elapsed time includes the proof runs that both
drivers have to do. The Mac host CPU ratio of 0.492
excludes work inside Docker, so it describes just the host.
Editing the proof saved less time. There were only three
readers to replace with one in that case.

The largest difference came when no reader ran. With one
thread auditing the 44 saved modules, the Linux repeat
went from a median 22.217 s to 5.395 s. The paired CPU ratio
was 0.163. On the Mac the median times were within 0.02 s
of each other, with a CPU ratio of 0.592 and an instruction
ratio of 0.890. The live tool check and all 44 entries were
still required each time.

The Linux offline ratio was close to one. On Mac each
of the four offline checks took longer with the new driver.
Its median instruction ratio was 1.000, yet the elapsed
ratio was 1.052 and the peak memory ratio 1.597. Both
drivers do the same checks in this step.

### Repeating the offline check

[Use two fixed proof stores](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/workbook_repeat.py) and verify
them in twelve more alternating pairs on the Mac. Both
stores have the same source and evidence identities as
in the main experiment. [Raw samples](data/repeat-mac.json).

| Driver | Elapsed s | CPU s | Peak MiB | G instructions |
| --- | ---: | ---: | ---: | ---: |
| Original | 3.671 / 3.873 | 3.660 / 3.843 | 88.227 / 192.057 | 28.187 / 28.325 |
| Shared | 3.821 / 3.890 | 3.811 / 3.846 | 96.641 / 206.758 | 28.249 / 28.287 |
| Paired ratio | 1.025 | 1.017 | 1.163 | 1.000 |

The new driver took longer in ten of the twelve pairs.
Peak memory on the original ranged from 88 to 252 MiB.
On the new one it ranged from 97 to 241 MiB. These figures
give no reason to promise faster offline verification.
Both versions read all the driver inputs into memory for
every proof audit, even when the verifier only needs their
digests. [Measure one file at a time](INPUTS.md).

## Reproduce

Download the [Mac](data/preparation-mac.json) and
[Linux](data/preparation-linux.json) observations or use the
files in the checkout containing this report. From the root
regenerate the table for each system.

```sh
export PYTHONPATH="$PWD/vox"
dir=benchmarks/programs
for sys in mac linux ; do
  python3 -B "$dir/workbook_report.py" \
    "$dir/data/preparation-$sys.json" \
    --baseline "$dir/data/workbook-$sys.json"
done
```

To collect a fresh sample, check out `b75b5087` on each
host. [Configure AnTT](../../GUIDE.md#configure-antt-once).
The second checkout supplies the reference driver.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox" LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-workbook.XXXXXXXX")
mkdir "$out/ref"
git archive 5f81268497879a3b15f4f0f9a440dd8bb47f8862 | tar xf - -C "$out/ref"
python3 -B benchmarks/programs/workbook_cost.py \
  "$out/preparation.json" --rounds 4 --jobs 8 --reference "$out/ref"
printf '%s\n' "$out"
```

To count the calls, run the following from the checkout with
this report. The script runs the actual project build, then
audits all 44 results and reuses the project. The reference
accepts the original 44 and 17 preparations.

```sh
set -eu
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-trace.XXXXXXXX")
trace="$out/trace_workbook.py"
cp benchmarks/programs/trace_workbook.py "$trace"
mkdir "$out/ref" "$out/shared"
git archive 5f8126849787 | tar xf - -C "$out/ref"
git archive b75b5087249f | tar xf - -C "$out/shared"
(cd "$out/ref" && PYTHONPATH="$PWD/vox:$PWD/benchmarks/programs" \
  python3 -B "$trace" --reference)
(cd "$out/shared" && PYTHONPATH="$PWD/vox:$PWD/benchmarks/programs" \
  python3 -B "$trace")
```

If you want to check the offline step alone, start in the
checkout containing this report. Use persistent input stores
for the duration of the experiment. The following commands
create two fresh stores, verify them twelve times each and
remove them when the experiment finishes. Run on the same
system and toolchain as the paired data, or supply your own
corresponding pair as the baseline.

```sh
set -eu
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-repeat.XXXXXXXX")
mkdir "$out/ref" "$out/new"
git archive 5f8126849787 | tar xf - -C "$out/ref"
git archive b75b5087249f | tar xf - -C "$out/new"
cp benchmarks/programs/workbook_repeat.py "$out"
base="$PWD/benchmarks/programs/data/preparation-mac.json"
cd "$out/new"
export PYTHONPATH="$PWD/vox:$PWD/benchmarks/programs"
python3 -B "$out/workbook_repeat.py" "$out/repeat.json" \
  --reference "$out/ref" --baseline "$base"
```
