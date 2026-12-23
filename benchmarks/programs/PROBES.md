# Which array did I check?

[The probe](../../examples/probes/) reads an integer and
a Boolean from two arrays. Both reads require `inside`.
[Try checking the first array twice](../../GUIDE.md#can-i-write-one-guard-for-different-arrays).

With all switches enabled, four domains beat the direct
loop in all twelve rounds on both machines. With partial
coverage the same change lost eight rounds on the Mac
and all twelve in the guest. The contract is the same.
The data decides how much work each call does.

## One predicate at two element types

Measured [d9ea4c7e](https://github.com/querygraph/vox/commit/d9ea4c7e32cbe5e62cd21f45657641afbc4e5fe0)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Seven claims cover the helpers and the client. Two
checked conclusions use the same predicate at different
element types. The guards themselves are ordinary code.
Vox proves the client uses them correctly. An independent
compilation without the proof tools reproduced the objects.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | online | prove | 5.876 / 6.163 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | online | first build | 7.089 / 8.161 | 1.20 | 1.36 | 1.26 | 3.87 |
| Mac | online | repeat, 1 worker | 1.672 / 1.805 | 0.28 | 0.20 | 0.71 | 1.58 |
| Mac | online | repeat, 4 workers | 0.899 / 0.986 | 0.15 | 0.22 | 0.75 | 1.58 |
| Mac | online | verify | 0.279 / 0.306 | 0.05 | 0.04 | 0.36 | 0.22 |
| Linux VM | online | prove | 5.787 / 6.642 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | online | first build | 7.221 / 8.303 | 1.22 | 1.32 | 1.00 | — |
| Linux VM | online | repeat, 1 worker | 1.754 / 1.829 | 0.28 | 0.17 | 1.00 | — |
| Linux VM | online | repeat, 4 workers | 0.931 / 0.981 | 0.15 | 0.18 | 1.00 | — |
| Linux VM | online | verify | 0.271 / 0.309 | 0.05 | 0.03 | 0.20 | — |

The median time for the seven claims was 6.163 s on
the Mac and 6.642 s in the Linux guest. Four workers
cut the median repeat build from 1.805 to 0.986 s and
from 1.829 to 0.981 s respectively. They won all ten
pairs on each machine.

Another build occupied the Mac during measurement.
The first four cold builds took 7.089 to 7.131 s,
the sixth took 17.693 s and its repeat builds slowed
too. All ten rounds are included. Use the paired
comparisons to choose between settings on a given
machine. The absolute times depend on other work.

## A batch of 262,144 probes

[The driver](probes.ml) initializes integer levels that
include both limits and makes two kinds of switch table.

- `online` has an enabled switch for every level.
- `partial` covers the first half of the levels and
  enables only indices divisible by three. This gives
  43,691 present answers. The rest are missing or off.

A batch calls `Probe.sample` for every index and checks
the actual tag and value against an answer prepared in
advance. The direct driver uses `Iarray.init`. The others
use the measured version of Aurox and a grain of 1,024.
One domain runs inline. Higher capacities reuse a pool.
The seven claims concern `Probe`, with scheduling supplied
by the benchmark.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | online | direct | 6.688 / 6.852 | 1.00× | 1.00 | 35.3 | 6.000 | 1.00 |
| Mac | online | 1 | 6.947 / 7.146 | 0.96× | 1.04 | 36.3 | 6.000 | 1.05 |
| Mac | online | 2 | 5.881 / 6.644 | 1.03× | 1.46 | 59.1 | 8.002 | 1.35 |
| Mac | online | 4 | 4.955 / 5.300 | 1.30× | 1.59 | 70.0 | 8.003 | 1.42 |
| Mac | online | 8 | 4.639 / 5.113 | 1.34× | 1.89 | 75.3 | 8.006 | 1.53 |
| Mac | partial | direct | 3.780 / 3.946 | 1.00× | 1.00 | 20.6 | 2.667 | 1.00 |
| Mac | partial | 1 | 4.057 / 4.178 | 0.92× | 1.08 | 19.6 | 2.667 | 1.09 |
| Mac | partial | 2 | 4.503 / 4.784 | 0.82× | 1.75 | 48.9 | 4.668 | 1.58 |
| Mac | partial | 4 | 3.559 / 4.003 | 0.98× | 1.90 | 51.8 | 4.670 | 1.59 |
| Mac | partial | 8 | 3.827 / 4.085 | 0.97× | 2.37 | 59.3 | 4.673 | 1.68 |
| Linux VM | online | direct | 6.299 / 6.475 | 1.00× | 1.00 | 37.4 | 6.000 | — |
| Linux VM | online | 1 | 6.713 / 6.817 | 0.94× | 1.06 | 37.4 | 6.000 | — |
| Linux VM | online | 2 | 6.041 / 6.396 | 1.02× | 1.52 | 44.5 | 8.002 | — |
| Linux VM | online | 4 | 5.220 / 5.682 | 1.14× | 1.85 | 43.9 | 8.003 | — |
| Linux VM | online | 8 | 7.619 / 7.958 | 0.80× | 3.08 | 52.3 | 8.006 | — |
| Linux VM | partial | direct | 3.276 / 3.405 | 1.00× | 1.00 | 21.7 | 2.667 | — |
| Linux VM | partial | 1 | 3.823 / 3.900 | 0.87× | 1.15 | 21.7 | 2.667 | — |
| Linux VM | partial | 2 | 4.518 / 4.657 | 0.73× | 1.98 | 29.7 | 4.668 | — |
| Linux VM | partial | 4 | 4.764 / 5.046 | 0.69× | 2.74 | 33.0 | 4.670 | — |
| Linux VM | partial | 8 | 6.987 / 7.541 | 0.45× | 5.20 | 39.1 | 4.673 | — |

With all switches enabled, moving from the direct
loop to four domains took the Mac median from 6.852
to 5.300 ms and the Linux median from 6.475 to
5.682 ms. The paired speedups were 1.30× and 1.14×.
CPU time rose to 1.59 and 1.85 times the direct cost.
Mac instructions rose to 1.42 times the direct count.

At eight domains the Mac took 4.639 ms at best and
5.113 ms at the median. It beat the direct run twelve
times. The guest took 7.619 and 7.958 ms and lost
every round against its own direct run. Four domains
gave the guest its best median for the complete batch.

The partial table makes many calls return early.
At direct speed, 43,691 present readings took 3.946 ms
at the median on the Mac and 3.405 ms in the guest.
Four domains took 4.003 and 5.046 ms. The eight-domain
guest spent 5.20 times the direct CPU time and took
more than twice as long.

Each present answer allocates a 16-byte option.
The difference between the two workloads is exactly
218,453 such answers, or 3,495,248 bytes per batch,
at every capacity on both systems. Eight domains
allocated 8.006 MiB with all switches enabled and
4.673 MiB with partial coverage. The corresponding
Mac peak resident sizes were 75.3 and 59.3 MiB.
The same compiled function handles both workloads.
The difference measures the input and the work it
induces, including the check of each answer.

## Reproduce

Read the individual observations.

- build-online · [Mac](data/build-online-mac.json) · [Linux](data/build-online-linux.json)
- online · [Mac](data/online-mac.json) · [Linux](data/online-linux.json)
- partial · [Mac](data/partial-mac.json) · [Linux](data/partial-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build online --run online partial
```

For fresh measurements, start at the root of the measured
commit, `d9ea4c7e`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-online.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-online-$host.json" --program online --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/online-$host.json" --program online \
  --pair partial "$out/partial-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
