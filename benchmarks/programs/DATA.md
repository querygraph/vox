# Can we afford hand proofs in a data pipeline?

The [readings project](../../examples/data/) has two modules.
`channel` decides which readings to use. Vox generates seven
proof cases. In `pack`, the author proves by induction that
every reading in the result is present. A second theorem rules
out discarding, duplicating and reordering the values.
[Try writing both kinds of proof](../../GUIDE.md#how-can-a-correct-proof-lose-all-the-readings).

The Mac verified a fresh `pack` in a median 7.55 seconds,
including compilation and both AnTT kernels. The Linux guest
took 6.66 seconds. Neither native executable contains a prover.
The checked objects matched the corresponding direct build on
each host.

## From source to a checked object

Measured [54eeaa89](https://github.com/querygraph/vox/commit/54eeaa89169cf0329fa2bd9101c50f23138dd05b)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Each command checks the same claims for its module.
`channel` has two Boolean properties over user-defined
variants and options. `pack` has the exact generated goal and
a separate law, a signature and two recursive proofs. The two
programs do different work. Their times compare the two
workflows as a whole.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | channel | prove | 5.760 / 5.887 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | channel | first build | 7.063 / 7.251 | 1.23 | 1.43 | 1.46 | 3.90 |
| Mac | channel | repeat, 1 worker | 1.764 / 1.803 | 0.30 | 0.23 | 0.48 | 1.57 |
| Mac | channel | repeat, 4 workers | 0.964 / 0.997 | 0.17 | 0.26 | 0.60 | 1.59 |
| Mac | channel | verify | 0.275 / 0.280 | 0.05 | 0.04 | 0.23 | 0.21 |
| Mac | pack | prove | 7.145 / 7.551 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | pack | first build | 8.483 / 9.082 | 1.19 | 1.43 | 1.43 | 3.90 |
| Mac | pack | repeat, 1 worker | 1.867 / 1.968 | 0.26 | 0.24 | 0.52 | 1.57 |
| Mac | pack | repeat, 4 workers | 1.016 / 1.064 | 0.14 | 0.26 | 0.65 | 1.58 |
| Mac | pack | verify | 0.274 / 0.304 | 0.04 | 0.04 | 0.23 | 0.21 |
| Linux VM | channel | prove | 5.186 / 5.387 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | channel | first build | 7.346 / 7.538 | 1.41 | 1.53 | 1.07 | — |
| Linux VM | channel | repeat, 1 worker | 1.946 / 1.988 | 0.37 | 0.23 | 1.00 | — |
| Linux VM | channel | repeat, 4 workers | 1.305 / 1.348 | 0.25 | 0.29 | 1.00 | — |
| Linux VM | channel | verify | 0.242 / 0.251 | 0.05 | 0.03 | 0.26 | — |
| Linux VM | pack | prove | 6.447 / 6.656 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | pack | first build | 8.620 / 8.764 | 1.32 | 1.41 | 1.07 | — |
| Linux VM | pack | repeat, 1 worker | 1.934 / 1.970 | 0.30 | 0.18 | 1.00 | — |
| Linux VM | pack | repeat, 4 workers | 1.300 / 1.318 | 0.20 | 0.23 | 1.00 | — |
| Linux VM | pack | verify | 0.240 / 0.250 | 0.04 | 0.02 | 0.26 | — |

The four-worker repeat used 14% of the fresh `pack` time on
the Mac and 20% in the guest. On Mac it used 1.58 times as
many measured instructions as `prove`. This counter includes
the work to identify the tools during a build but excludes the
proof work running in Docker. Offline verification was fastest.
It checks consistency against a trusted local record.

The extra time for `pack` over `channel` includes a different
interface, program and theorem. It cannot tell us whether a
hand proof takes longer than a generated proof of the same
proposition.

## From readings to values

Use the installed Aurox 0.3.0 library and a reusable pool. Time
1,024 lists of length 256 per batch. The parallel version assigns
eight lists per chunk. One result per list
says whether every output agreed with an independent reference.
The harness checks all of those results.

- [Channel](channels.ml) receives pairs of sensor samples. Each
  sample can be missing, conflicting or a reading. The reference
  picks the first available value. Check the actual payload too.
- [Pack](packets.ml) replaces every third reading with a gap
  before the batch. Check the returned list against the input,
  skipping only the gaps. A missing, repeated or reordered
  element fails the run.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | channel | direct | 5.205 / 5.445 | 1.00× | 1.00 | 29.4 | 0.008 | 1.00 |
| Mac | channel | 1 | 5.010 / 5.707 | 0.98× | 1.02 | 29.4 | 0.008 | 1.00 |
| Mac | channel | 2 | 2.619 / 2.896 | 1.98× | 1.00 | 30.3 | 0.033 | 1.20 |
| Mac | channel | 4 | 1.314 / 1.424 | 3.75× | 1.04 | 30.8 | 0.034 | 1.66 |
| Mac | channel | 8 | 0.721 / 0.765 | 7.05× | 1.05 | 31.3 | 0.037 | 2.39 |
| Mac | pack | direct | 2.603 / 2.855 | 1.00× | 1.00 | 19.1 | 6.674 | 1.00 |
| Mac | pack | 1 | 2.251 / 2.732 | 1.05× | 0.95 | 19.1 | 6.674 | 1.00 |
| Mac | pack | 2 | 1.243 / 1.398 | 2.02× | 0.97 | 27.6 | 6.699 | 1.29 |
| Mac | pack | 4 | 0.766 / 0.830 | 3.36× | 1.11 | 38.3 | 6.701 | 1.86 |
| Mac | pack | 8 | 0.544 / 0.610 | 4.76× | 1.44 | 51.1 | 6.704 | 2.87 |
| Linux VM | channel | direct | 4.888 / 5.268 | 1.00× | 1.00 | 31.4 | 0.008 | — |
| Linux VM | channel | 1 | 5.147 / 5.518 | 0.95× | 1.06 | 31.5 | 0.008 | — |
| Linux VM | channel | 2 | 2.574 / 2.770 | 1.90× | 1.01 | 32.2 | 0.033 | — |
| Linux VM | channel | 4 | 1.498 / 1.539 | 3.37× | 1.01 | 32.5 | 0.034 | — |
| Linux VM | channel | 8 | 1.442 / 1.630 | 3.27× | 1.13 | 32.9 | 0.037 | — |
| Linux VM | pack | direct | 2.299 / 2.546 | 1.00× | 1.00 | 21.1 | 6.674 | — |
| Linux VM | pack | 1 | 2.424 / 2.713 | 0.99× | 1.01 | 21.2 | 6.674 | — |
| Linux VM | pack | 2 | 1.519 / 1.637 | 1.55× | 1.22 | 29.1 | 6.699 | — |
| Linux VM | pack | 4 | 1.069 / 1.148 | 2.25× | 1.44 | 40.8 | 6.701 | — |
| Linux VM | pack | 8 | 1.563 / 1.775 | 1.41× | 2.11 | 53.9 | 6.704 | — |

On the Mac all eight domains helped. The speedup reached
7.05× for `channel` and 4.76× for `pack`. The instructions
column covers the whole native process including setup. For
`pack`, eight domains used 1.44 times the loop CPU and raised
peak RSS from 19.1 to 51.1 MiB. Each batch also allocated about
6.7 MiB. The list builder allocates a new spine, while the
channel comparison allocates very little.

On Linux, four domains gave the lowest median for both
workloads. At eight the `channel` minimum improved slightly,
but its median grew. For `pack`, even the best eight-domain
batch took longer than the four-domain median. Total CPU
rose too. The VM offers eight virtual CPUs on the same Mac.
These samples establish a useful capacity for this input.
They cannot isolate the contributions of memory management
and host scheduling.

## Reproduce

Read the individual observations.

- build-channel · [Mac](data/build-channel-mac.json) · [Linux](data/build-channel-linux.json)
- build-pack · [Mac](data/build-pack-mac.json) · [Linux](data/build-pack-linux.json)
- channel · [Mac](data/channel-mac.json) · [Linux](data/channel-linux.json)
- pack · [Mac](data/pack-mac.json) · [Linux](data/pack-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build channel pack --run channel pack
```

For fresh measurements, start at the root of the measured
commit, `54eeaa89`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-channel.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
for p in channel pack ; do
  python3 -B benchmarks/programs/build_cost.py \
    "$out/build-$p-$host.json" --program "$p" --rounds 10
  python3 -B benchmarks/programs/trees.py \
    "$out/$p-$host.json" --program "$p" --rounds 12 --runs 16
done
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
