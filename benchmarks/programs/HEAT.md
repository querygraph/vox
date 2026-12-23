# Should the grain be a parameter?

The [temperature mask](../../examples/heat/heat.ml) has
two versions of the same loop. One asks for eight domains
and ranges of 256 readings. The other gets both numbers
from its caller. Does fixing those values buy speed?

Fixing the arguments in the source bought no consistent
advantage. At two and four domains the paired median
times of the two loops agreed to within 1% on each host.
The direct map won every multi-domain comparison.

## Checking the caller's choice

Measured [4c3d1029](https://github.com/querygraph/vox/commit/4c3d10297ffd0b9ce7834e03df844b912d782a85)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The six program claims cover the predicate, three range
calls, the parallel initializer and the direct map. Thirty
scheduler claims cover the runtime. Both kinds of worker
require positive settings. [Try the empty input](../../GUIDE.md#what-if-both-settings-are-wrong)
to see which argument each interface checks first.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | thermal | prove | 8.515 / 8.586 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | thermal | first build | 9.781 / 10.003 | 1.16 | 1.53 | 1.00 | 3.52 |
| Mac | thermal | repeat, 1 worker | 1.644 / 1.675 | 0.20 | 0.31 | 0.29 | 1.40 |
| Mac | thermal | repeat, 4 workers | 0.936 / 0.951 | 0.11 | 0.32 | 0.31 | 1.40 |
| Mac | thermal | verify | 0.330 / 0.333 | 0.04 | 0.07 | 0.19 | 0.27 |
| Linux VM | thermal | prove | 8.221 / 8.626 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | thermal | first build | 9.439 / 9.572 | 1.15 | 1.33 | 1.00 | — |
| Linux VM | thermal | repeat, 1 worker | 1.574 / 1.620 | 0.19 | 0.18 | 0.68 | — |
| Linux VM | thermal | repeat, 4 workers | 0.869 / 0.914 | 0.11 | 0.19 | 0.68 | — |
| Linux VM | thermal | verify | 0.308 / 0.318 | 0.04 | 0.04 | 0.18 | — |

The 36 claims took a median of 8.586 seconds to prove
on the Mac and 8.626 in the guest. A repeat build
with four workers took 0.951 and 0.914 seconds. The
one-worker repeat took about 1.7 times as long on both
hosts. Its instruction count on the Mac was about the
same. Offline verification of the saved files took
roughly a third of a second.

## Keep the actual partition fixed

[The driver](heat_scan.ml) prepares 262,144 temperatures.
An independent initializer computes a Boolean mask and
every batch checks all the positions against it.

- Both direct rows call the same immutable map.
- `thermal` runs the loop with literals in the call.
- `tuned` supplies the same two values to the public
  function. The caller and the compiler may specialize
  this call. These figures describe this executable.

Both range loops divide the work into 1,024 pieces and
reuse the pool. Each makes an output array, collects the
unit replies and copies the completed values. At one
domain the same range loop runs on the coordinator.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | thermal | direct | 2.597 / 2.731 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | thermal | 1 | 2.838 / 2.946 | 0.91× | 1.10 | 14.4 | 4.009 | 1.10 |
| Mac | thermal | 2 | 3.030 / 3.463 | 0.79× | 1.44 | 39.9 | 4.017 | 1.11 |
| Mac | thermal | 4 | 3.265 / 3.614 | 0.74× | 1.74 | 49.4 | 4.019 | 1.14 |
| Mac | thermal | 8 | 3.821 / 4.077 | 0.67× | 2.44 | 56.4 | 4.022 | 1.24 |
| Mac | tuned | direct | 2.605 / 2.637 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | tuned | 1 | 2.772 / 2.892 | 0.93× | 1.08 | 14.4 | 4.009 | 1.10 |
| Mac | tuned | 2 | 3.216 / 3.371 | 0.78× | 1.47 | 38.9 | 4.017 | 1.13 |
| Mac | tuned | 4 | 3.103 / 3.604 | 0.73× | 1.77 | 51.4 | 4.019 | 1.16 |
| Mac | tuned | 8 | 3.675 / 3.939 | 0.68× | 2.40 | 54.1 | 4.022 | 1.24 |
| Linux VM | thermal | direct | 2.340 / 2.395 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | thermal | 1 | 3.035 / 3.121 | 0.77× | 1.30 | 18.3 | 4.009 | — |
| Linux VM | thermal | 2 | 3.290 / 3.366 | 0.71× | 1.65 | 24.8 | 4.017 | — |
| Linux VM | thermal | 4 | 4.214 / 4.396 | 0.55× | 2.67 | 26.8 | 4.019 | — |
| Linux VM | thermal | 8 | 6.847 / 7.076 | 0.34× | 5.89 | 25.3 | 4.022 | — |
| Linux VM | tuned | direct | 2.329 / 2.376 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | tuned | 1 | 3.009 / 3.115 | 0.76× | 1.31 | 18.3 | 4.009 | — |
| Linux VM | tuned | 2 | 3.261 / 3.381 | 0.69× | 1.68 | 26.5 | 4.017 | — |
| Linux VM | tuned | 4 | 4.181 / 4.364 | 0.54× | 2.75 | 26.9 | 4.019 | — |
| Linux VM | tuned | 8 | 6.617 / 6.992 | 0.34× | 5.88 | 25.6 | 4.022 | — |

At two domains the paired median of fixed time divided
by configurable time was 0.998 on the Mac and 1.005 in
the Linux guest. At four domains it was 1.003 and 1.004.
At eight domains the configurable loop won nine of the
twelve pairs on the Mac. On Linux the wins split evenly.
Even the two direct controls, which call the same code,
differed by 2.9% on the Mac and 1.1% on Linux.

Both parallel versions allocated exactly the same number
of bytes at every setting. The direct map allocated
2,097,160 bytes per batch. Each eight-domain loop used
4,217,112 bytes. The extra array and final copy matter
when each position needs only a comparison.

At eight domains the two loops used 2.40 to 2.44 times
the CPU time of the direct map on the Mac. Each retired
24% more instructions. The guest used about 5.9 times
the CPU time and did not expose instruction counts.

## Reproduce

Read the individual observations.

- build-thermal · [Mac](data/build-thermal-mac.json) · [Linux](data/build-thermal-linux.json)
- thermal · [Mac](data/thermal-mac.json) · [Linux](data/thermal-linux.json)
- tuned · [Mac](data/tuned-mac.json) · [Linux](data/tuned-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build thermal --run thermal tuned
```

For fresh measurements, start at the root of the measured
commit, `4c3d1029`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-thermal.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-thermal-$host.json" --program thermal --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/thermal-$host.json" --program thermal \
  --pair tuned "$out/tuned-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
