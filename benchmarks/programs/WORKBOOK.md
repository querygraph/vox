# How long does a project check take?

[The workbook](../../examples/workbook/) gathers 44 library
modules into one OxCaml project. Two callers use `wire.ml`.
[The project summary](../../GUIDE.md#which-functions-have-proofs)
tells us which functions have proofs.

A cold check took a little over two minutes on each system.
Changing a comment in one proof rebuilt three targets. The
unchanged check on Linux took about as long as checking
that edit, even though it reused every proof.

## What changed

The [measured revision](https://github.com/querygraph/vox/commit/5f81268497879a3b15f4f0f9a440dd8bb47f8862)
reports 201 functions, 161 with direct claims. We verified
the identities and counts of those functions against the
individual reports. A helper can be used in a proof without
having a direct claim. In particular this fraction is not a
measure of how much of a program is correct.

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

## Four rounds per driver

Each cell gives the minimum and median. CPU is in seconds,
peak process memory in MiB and instructions in billions.
Wall time on Mac includes waiting for AnTT in Docker. The
Mac CPU and instruction counters exclude that service.
A dash marks a missing instruction counter.

### macOS

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | current | 127.725 / 131.683 | 555.269 / 558.584 | 604.500 / 649.191 | 939.502 / 943.201 |
| repeat | current | 4.105 / 4.124 | 8.281 / 8.328 | 194.125 / 204.186 | 43.247 / 43.268 |
| offline | current | 3.216 / 3.238 | 3.210 / 3.228 | 71.109 / 72.244 | 28.274 / 28.299 |
| edit | current | 13.211 / 13.353 | 36.506 / 37.008 | 290.727 / 357.289 | 99.307 / 99.704 |

### Linux

| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |
|---|---|---:|---:|---:|---:|
| cold | current | 124.324 / 133.939 | 676.043 / 686.135 | 589.145 / 649.625 | — |
| repeat | current | 20.060 / 20.172 | 37.359 / 37.742 | 150.031 / 153.199 | — |
| offline | current | 4.081 / 4.126 | 4.080 / 4.124 | 45.180 / 46.984 | — |
| edit | current | 19.589 / 19.807 | 51.916 / 52.368 | 329.910 / 332.322 | — |

The cold check had to establish every claim, including those
in the libraries used by the greenhouse controller. Elapsed
medians were 131.683 s on the Mac and 133.939 s in the guest.
Peak process memory was about 650 MiB on both systems.

Changing one line in the shared proof reduced reuse from
44 targets to 41. The median time on the Mac went from
4.124 s to 13.353 s. The corresponding CPU medians rose
from 8.328 s to 37.008 s, excluding the proof assistant in
the VM. The instruction medians more than doubled.

The Linux repeat and edit times were 20.172 s and 19.807 s.
The edit took more CPU time, 52.368 s against 37.742 s.
This driver uses eight threads to audit a fully saved project
but only three for a project with three misses. Checking all
the saved records offline in manifest order took 4.126 s.
Offline verification also uses the recorded tool identity.
To distinguish the effects, we need to change the audit
schedule while keeping the live tool check.

## Reproduce

Download the [Mac](data/workbook-mac.json) and
[Linux](data/workbook-linux.json) observations or use the
files in the checkout containing this report. From the root
regenerate the table for each system.

```sh
export PYTHONPATH="$PWD/vox"
dir=benchmarks/programs
for sys in mac linux ; do
  python3 -B "$dir/workbook_report.py" \
    "$dir/data/workbook-$sys.json"
done
```

To collect a fresh sample, check out `5f812684` on each
host. [Configure AnTT](../../GUIDE.md#configure-antt-once).

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox" LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-workbook.XXXXXXXX")
python3 -B benchmarks/programs/workbook_cost.py \
  "$out/workbook.json" --rounds 4 --jobs 8
printf '%s\n' "$out"
```
