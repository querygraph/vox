# How much does it cost to reject a batch?

Two [public functions](../../examples/telemetry/telemetry.mli)
validate optional readings. On success, one uses a direct
map and the other starts parallel work. Every permitted
schedule must publish the same readings in order.
Both return `None` on an incomplete batch.

Both functions read every input before rejecting a
batch missing its final reading. The allocation test
recorded zero bytes for every rejection on both systems.
On complete input the direct map finished first in
every pair.

## Check both public functions

Measured [761bb037](https://github.com/querygraph/vox/commit/761bb03737f3b3754e28c28edf68ff505c6870e6)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The six client claims cover one validator, one condition
on the result at each index, two workers and two callers.
Twelve scheduler claims support the parallel call.
[Read the proof walkthrough](../../GUIDE.md#can-a-parallel-call-hide-the-precondition).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | unpack | prove | 7.880 / 7.949 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | unpack | first build | 9.180 / 9.321 | 1.17 | 1.54 | 1.00 | 3.51 |
| Mac | unpack | repeat, 1 worker | 1.654 / 1.672 | 0.21 | 0.31 | 0.30 | 1.40 |
| Mac | unpack | repeat, 4 workers | 0.928 / 0.944 | 0.12 | 0.33 | 0.31 | 1.40 |
| Mac | unpack | verify | 0.323 / 0.330 | 0.04 | 0.07 | 0.19 | 0.26 |
| Linux VM | unpack | prove | 7.466 / 7.704 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | unpack | first build | 8.838 / 8.911 | 1.16 | 1.35 | 1.00 | — |
| Linux VM | unpack | repeat, 1 worker | 1.503 / 1.545 | 0.20 | 0.19 | 0.69 | — |
| Linux VM | unpack | repeat, 4 workers | 0.817 / 0.836 | 0.11 | 0.20 | 0.69 | — |
| Linux VM | unpack | verify | 0.278 / 0.288 | 0.04 | 0.04 | 0.17 | — |

At the median a new proof took 7.949 s on the Mac and
7.704 s in the guest. Four workers repeated the build
in 0.944 and 0.836 s. They used slightly more CPU than
a single worker and almost the same number of Mac
instructions. Verifying the saved record took 0.330
and 0.288 s.

## One complete batch, one missing reading

[The driver](accept_batch.ml) constructs 262,144 readings
before timing each version. Every call pays for a full
scan, including the calls that reject a batch.

- `unpack` supplies a reading at every position.
  A direct map or the parallel initializer unwraps
  every value. The caller checks the whole answer
  against the original signed integers.
- `incomplete` removes only the final reading. Neither
  worker should run. The caller expects `None`.

Both public operations use the same validator. A
parallel success requests up to eight domains in
chunks of 256. The runtime caps the domain count
at each measured capacity. Startup and teardown
are included for each batch. The rejection path does
not have an output comparison beyond checking `None`.

The allocation pass records the profiler's raw count
in bytes. An explicit `allocated 0` is a measurement.
The harness rejects a missing or malformed count.
Input construction happens before the profile starts.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | unpack | direct | 3.721 / 3.751 | 1.00× | 1.00 | 25.2 | 2.000 | 1.00 |
| Mac | unpack | 1 | 3.894 / 3.942 | 0.96× | 1.05 | 25.2 | 2.000 | 1.08 |
| Mac | unpack | 2 | 6.363 / 6.691 | 0.56× | 2.17 | 54.7 | 4.001 | 1.68 |
| Mac | unpack | 4 | 5.697 / 6.257 | 0.61× | 2.45 | 47.5 | 4.002 | 1.76 |
| Mac | unpack | 8 | 6.049 / 6.697 | 0.56× | 3.34 | 52.8 | 4.004 | 1.94 |
| Mac | incomplete | direct | 0.326 / 0.333 | 1.00× | 1.00 | 13.2 | 0.000 | 1.00 |
| Mac | incomplete | 1 | 0.325 / 0.329 | 1.00× | 1.00 | 13.2 | 0.000 | 1.00 |
| Mac | incomplete | 2 | 0.328 / 0.329 | 1.01× | 1.00 | 13.2 | 0.000 | 1.00 |
| Mac | incomplete | 4 | 0.329 / 0.341 | 0.97× | 1.04 | 13.2 | 0.000 | 1.00 |
| Mac | incomplete | 8 | 0.328 / 0.330 | 1.00× | 1.00 | 13.2 | 0.000 | 1.00 |
| Linux VM | unpack | direct | 2.986 / 3.018 | 1.00× | 1.00 | 27.4 | 2.000 | — |
| Linux VM | unpack | 1 | 3.440 / 3.547 | 0.86× | 1.17 | 27.4 | 2.000 | — |
| Linux VM | unpack | 2 | 6.064 / 6.309 | 0.48× | 2.65 | 31.5 | 4.001 | — |
| Linux VM | unpack | 4 | 7.453 / 7.783 | 0.39× | 4.40 | 34.8 | 4.002 | — |
| Linux VM | unpack | 8 | 9.105 / 9.516 | 0.32× | 7.92 | 38.5 | 4.004 | — |
| Linux VM | incomplete | direct | 0.151 / 0.161 | 1.00× | 1.00 | 15.3 | 0.000 | — |
| Linux VM | incomplete | 1 | 0.324 / 0.341 | 0.48× | 2.11 | 15.2 | 0.000 | — |
| Linux VM | incomplete | 2 | 0.325 / 0.339 | 0.47× | 2.11 | 15.2 | 0.000 | — |
| Linux VM | incomplete | 4 | 0.326 / 0.344 | 0.46× | 2.17 | 15.2 | 0.000 | — |
| Linux VM | incomplete | 8 | 0.333 / 0.340 | 0.47× | 2.13 | 15.2 | 0.000 | — |

On rejection, changing the domain limit from one to
eight had little effect. The validator always runs in
the caller. Mac medians for both paths ranged from
0.329 to 0.341 ms. The guest has a consistent gap
between the two entry points. The direct one took
0.161 ms and the other took about 0.34 ms at every
capacity, including one. These are different compiled
functions. The measurements do not explain that gap.

For an accepted batch the direct driver allocated
2,097,176 bytes. At eight domains the parallel driver
allocated 4,198,712. The input scan and the comparison
of the output are both sequential. Little work remains
to divide between workers.

At eight domains the Mac spent 3.34 times as much CPU
and executed 1.94 times as many instructions as the
direct version. Peak memory reached 52.8 MiB. The guest
spent 7.92 times as much CPU and reached 38.5 MiB.
A fresh set of workers per successful call did not pay
for itself in this example.

## Reproduce

Read the individual observations.

- build-unpack · [Mac](data/build-unpack-mac.json) · [Linux](data/build-unpack-linux.json)
- unpack · [Mac](data/unpack-mac.json) · [Linux](data/unpack-linux.json)
- incomplete · [Mac](data/incomplete-mac.json) · [Linux](data/incomplete-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build unpack --run unpack incomplete
```

For fresh measurements, start at the root of the measured
commit, `761bb037`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-unpack.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-unpack-$host.json" --program unpack --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/unpack-$host.json" --program unpack \
  --pair incomplete "$out/incomplete-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
