# Does an audit need the whole source tree in memory?

A [fresh check](PREPARATION.md) needs a private snapshot to
compile. Offline verification has to identify every input to
the compiler, including the code used to check the proof.
It can compute the identity without retaining the whole
snapshot until the last file has been read.

Memory fell in all 24 fixed-store pairs. We rejected this
first implementation for fresh builds. On Linux it lost
all four of them to the original. This page keeps those
measurements so we can see which work to change.

## The same files in both checks

The [reference driver](https://github.com/querygraph/vox/commit/b75b5087249f080dedc52bffe8562cec8721fb17)
collects the bytes before computing the file digests. The
[first streaming driver](https://github.com/querygraph/vox/commit/54a48360bffa206fc698d264ef7cc1f37f7276e3)
uses the same list of files, a private 256 KiB buffer and
the bytes returned by each read. An audit still rereads
each named file for every target. In this first experiment,
the separate toolchain check used a fresh 64 KiB buffer
for each file. An edited file with the
same timestamp must still invalidate the saved record.

[Tests](https://github.com/querygraph/vox/blob/v0.7.2/vox/test_project_reader.py) compare both ways
of computing the identity and exercise empty files, a short
last read, a missing input and a same-size edit that preserves
the timestamp. The experiment compares the compiled objects,
link order, claims, statements, dependencies, library and
proof tool identities with those from the original workbook.

## Four builds and twelve more audits per driver

We used [the same 44 modules](WORKBOOK.md), toolchains and
eight jobs. We measured the systems separately. In each of
four rounds per system, both drivers started from an empty
store, checked a second time, verified offline and rebuilt
the three targets affected by editing a proof. We alternated
the order, with each driver going first twice.

The last three rows on each system describe an independent
experiment. Build two new stores, one per driver. Keep them
fixed, then verify them offline in twelve alternating pairs.
A new process ran each command. We audited its results against
the identities from the first experiment after stopping
the clock.

The entries give the minimum and median. The ratios are the
median of the current value divided by its reference in the
same round. Peak memory is the largest resident set of a
process. Instructions are in billions. Host counters on the
Mac exclude the proof tools in Docker. Wall time includes
them. A dash marks an unavailable instruction counter.

### macOS

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 108.032 / 110.236 | 269.011 / 279.360 | 503.891 / 511.334 | 914.799 / 917.685 |
| cold | current | 90.475 / 91.669 | 260.578 / 265.383 | 433.559 / 455.998 | 889.014 / 889.629 |
| cold | ratio | 0.832 | 0.950 | 0.892 | 0.969 |
| repeat | reference | 3.990 / 4.093 | 4.778 / 4.819 | 122.727 / 142.918 | 38.475 / 38.539 |
| repeat | current | 3.829 / 3.855 | 4.598 / 4.619 | 58.703 / 70.363 | 38.041 / 38.063 |
| repeat | ratio | 0.963 | 0.966 | 0.475 | 0.988 |
| offline | reference | 3.208 / 3.273 | 3.197 / 3.265 | 73.125 / 79.883 | 28.251 / 28.271 |
| offline | current | 3.147 / 3.193 | 3.137 / 3.186 | 35.355 / 48.350 | 27.975 / 28.005 |
| offline | ratio | 0.982 | 0.983 | 0.624 | 0.990 |
| edit | reference | 12.370 / 12.500 | 24.578 / 24.938 | 235.922 / 239.998 | 98.855 / 99.195 |
| edit | current | 11.583 / 11.786 | 23.527 / 24.683 | 168.820 / 172.744 | 96.318 / 96.979 |
| edit | ratio | 0.932 | 0.967 | 0.724 | 0.978 |
| offline, fixed | reference | 3.197 / 3.266 | 3.190 / 3.255 | 59.738 / 87.635 | 28.228 / 28.251 |
| offline, fixed | current | 3.130 / 3.234 | 3.124 / 3.226 | 45.742 / 51.873 | 27.951 / 27.994 |
| offline, fixed | ratio | 0.982 | 0.983 | 0.641 | 0.991 |

### Linux

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | reference | 110.947 / 124.266 | 428.415 / 460.208 | 484.820 / 493.861 | — |
| cold | current | 145.463 / 165.405 | 440.910 / 526.767 | 469.793 / 472.443 | — |
| cold | ratio | 1.320 | 1.118 | 0.957 | — |
| repeat | reference | 5.168 / 5.332 | 6.416 / 6.588 | 121.664 / 121.783 | — |
| repeat | current | 4.386 / 5.042 | 5.611 / 6.092 | 121.973 / 122.281 | — |
| repeat | ratio | 0.939 | 0.922 | 1.004 | — |
| offline | reference | 4.094 / 4.198 | 4.092 / 4.196 | 45.027 / 45.324 | — |
| offline | current | 3.426 / 3.752 | 3.425 / 3.750 | 36.539 / 36.600 | — |
| offline | ratio | 0.915 | 0.915 | 0.808 | — |
| edit | reference | 18.338 / 19.065 | 39.075 / 40.644 | 172.730 / 180.967 | — |
| edit | current | 19.258 / 19.874 | 39.354 / 41.414 | 145.289 / 146.775 | — |
| edit | ratio | 1.027 | 0.997 | 0.827 | — |
| offline, fixed | reference | 4.922 / 5.064 | 4.920 / 5.062 | 44.137 / 45.680 | — |
| offline, fixed | current | 4.026 / 4.223 | 4.023 / 4.221 | 36.402 / 36.568 | — |
| offline, fixed | ratio | 0.820 | 0.821 | 0.798 | — |

## Why keep looking?

In the fixed-store test, the paired peak memory ratio was
0.641 on the Mac and 0.798 in the guest. Mac verification
time changed little, with a ratio of 0.982. Linux took less
time in all twelve pairs, with a median ratio of 0.820.

A cold build told a different story. The median paired
time ratio was 0.832 on the Mac and 1.320 on Linux. All four
Mac comparisons favored the change. All four Linux pairs
went the other way. Guest CPU time rose by a factor of
1.118 even though peak process memory fell.

What else does a cold build read? Every fresh module has
to identify its compiler, the archives and the interfaces
before publishing evidence. On the guest this meant 1,021
files per module. A single audit of saved evidence uses the
stored identity. It never starts those parallel reads.
[Our next comparison](TOOLCHAIN.md) groups those files by worker.

## Reproduce

The raw observations cover the [Mac builds](data/stream-mac.json),
[Mac audits](data/stream-repeat-mac.json), [Linux builds](data/stream-linux.json)
and [Linux audits](data/stream-repeat-linux.json).
From the checkout with this report, regenerate both tables.
Keep the chain of reference drivers in order.

```sh
export PYTHONPATH="$PWD/vox"
dir=benchmarks/programs
for sys in mac linux ; do
  python3 -B "$dir/workbook_report.py" \
    "$dir/data/stream-$sys.json" \
    --baseline "$dir/data/preparation-$sys.json" \
    --baseline "$dir/data/workbook-$sys.json" \
    --repeat "$dir/data/stream-repeat-$sys.json"
done
```

For a fresh comparison, use revision `54a48360bffa` with
[AnTT configured](../../GUIDE.md#configure-antt-once). Run
from the root on each host separately.

```sh
set -eu
export PYTHONPATH="$PWD/vox" LEANOX_MAX_DOMAINS=8
dir=benchmarks/programs
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-inputs.XXXXXXXX")
mkdir "$out/ref"
git archive b75b5087249f | tar xf - -C "$out/ref"
python3 -B "$dir/workbook_cost.py" "$out/stream.json" \
  --rounds 4 --jobs 8 --reference "$out/ref"
python3 -B "$dir/workbook_repeat.py" "$out/stream-repeat.json" \
  --reference "$out/ref" --baseline "$out/stream.json"
printf '%s\n' "$out"
```
