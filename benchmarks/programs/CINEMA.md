# What happens at the last frame?

[The player](../../examples/cinema/player.ml) returns
the next frame if a position is valid. It uses the
library's input test before it requests an advance.
At the last frame, the result is zero. [Run it with
the original printer](../../GUIDE.md#can-i-check-part-of-a-library).

The player and its library agreed with an independent
answer on 66,355 inputs, including the wrap at the
largest integer. Checking caught a call to the logger,
a missing upper bound, a hidden obligation and an
advance that wrapped to the wrong frame.

## One verified call across a public interface

Measured [9bf12818](https://github.com/querygraph/vox/commit/9bf1281894e2ce86070431ada3b560079ef470a4)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The four provider claims cover the two predicates,
the private helper and the exported operation. The
two remaining claims cover the caller and its property.
The library also exports a printer and a logger.
Neither operation participates in the proof.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | cinema | prove | 5.471 / 5.554 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | cinema | first build | 6.704 / 6.794 | 1.22 | 1.62 | 1.00 | 3.09 |
| Mac | cinema | repeat, 1 worker | 1.631 / 1.644 | 0.30 | 0.36 | 0.29 | 1.18 |
| Mac | cinema | repeat, 4 workers | 0.908 / 0.917 | 0.17 | 0.38 | 0.30 | 1.17 |
| Mac | cinema | verify | 0.290 / 0.295 | 0.05 | 0.07 | 0.14 | 0.19 |
| Linux VM | cinema | prove | 5.288 / 5.332 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | cinema | first build | 6.367 / 6.412 | 1.20 | 1.47 | 1.00 | — |
| Linux VM | cinema | repeat, 1 worker | 1.478 / 1.486 | 0.28 | 0.27 | 0.68 | — |
| Linux VM | cinema | repeat, 4 workers | 0.785 / 0.809 | 0.15 | 0.28 | 0.68 | — |
| Linux VM | cinema | verify | 0.247 / 0.254 | 0.05 | 0.04 | 0.14 | — |

The median proof took 5.554 s on the Mac and
5.332 s in Linux. Four workers cut the repeat
build from 1.644 to 0.917 s on the Mac and from
1.486 to 0.809 s in the guest. CPU time rose
slightly. The Mac instruction ratios were 1.18
and 1.17 relative to a proof. Checking the saved
evidence took 0.295 and 0.254 s.

## Play a film with 256 frames

[The driver](cinema.ml) prepares 262,144 independent
frame requests and the expected answers before timing.
The last valid frame is 255. We use the remainder on
division by 256 to compute the reference answer.
The checked library uses a branch.

- `cinema` advances each valid frame 1,024 times.
- `offscreen` uses a valid request half the time.
  It also requests the two signed limits, −1 and 256.

Both workloads call the verified `Player.next` at
every position. The [outer driver](runner.ml)
compares each result with its expected option and
collects a complete array of Boolean answers. The
driver runs directly, inline with one worker, or
with a pool. Allocation includes the pool setup.
Elapsed time measures batches on existing workers.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | cinema | direct | 3.590 / 3.706 | 1.00× | 1.00 | 25.3 | 2.000 | 1.00 |
| Mac | cinema | 1 | 3.585 / 3.746 | 1.00× | 1.00 | 25.3 | 2.000 | 1.02 |
| Mac | cinema | 2 | 4.556 / 4.864 | 0.76× | 1.90 | 52.8 | 4.002 | 1.53 |
| Mac | cinema | 4 | 3.638 / 3.974 | 0.92× | 1.97 | 56.3 | 4.003 | 1.60 |
| Mac | cinema | 8 | 3.730 / 4.025 | 0.91× | 2.40 | 62.0 | 4.006 | 1.86 |
| Mac | offscreen | direct | 3.252 / 3.363 | 1.00× | 1.00 | 21.3 | 2.000 | 1.00 |
| Mac | offscreen | 1 | 3.213 / 3.329 | 1.00× | 1.00 | 21.3 | 2.000 | 1.02 |
| Mac | offscreen | 2 | 3.908 / 4.359 | 0.76× | 1.87 | 46.7 | 4.002 | 1.58 |
| Mac | offscreen | 4 | 3.496 / 3.672 | 0.92× | 2.03 | 54.3 | 4.003 | 1.58 |
| Mac | offscreen | 8 | 3.605 / 3.757 | 0.90× | 2.46 | 61.2 | 4.006 | 1.70 |
| Linux VM | cinema | direct | 3.482 / 3.509 | 1.00× | 1.00 | 27.4 | 2.000 | — |
| Linux VM | cinema | 1 | 3.401 / 3.532 | 1.00× | 1.00 | 27.5 | 2.000 | — |
| Linux VM | cinema | 2 | 4.132 / 4.555 | 0.78× | 1.89 | 35.7 | 4.002 | — |
| Linux VM | cinema | 4 | 4.337 / 4.828 | 0.73× | 2.49 | 37.9 | 4.003 | — |
| Linux VM | cinema | 8 | 5.973 / 6.326 | 0.56× | 3.99 | 38.3 | 4.006 | — |
| Linux VM | offscreen | direct | 3.045 / 3.133 | 1.00× | 1.00 | 23.4 | 2.000 | — |
| Linux VM | offscreen | 1 | 2.988 / 3.079 | 1.02× | 0.98 | 23.4 | 2.000 | — |
| Linux VM | offscreen | 2 | 3.938 / 4.247 | 0.73× | 1.95 | 31.5 | 4.002 | — |
| Linux VM | offscreen | 4 | 4.114 / 4.558 | 0.68× | 2.63 | 36.0 | 4.003 | — |
| Linux VM | offscreen | 8 | 6.074 / 6.368 | 0.49× | 4.54 | 36.3 | 4.006 | — |

For this small calculation the direct loop beat a
pool of two or more workers in 143 of 144 pairs.
The exception was a four-domain Mac run on valid
frames. The direct median was 3.706 ms on that host
and 3.509 ms on Linux. Rejecting half the requests
cut these to 3.363 and 3.133 ms. The mixed input
won all twelve direct pairs on each system.

At eight domains on valid frames the CPU ratios
were 2.40 on the Mac and 3.99 in the guest. Peak
resident memory reached 62.0 and 38.3 MiB. The Mac
ran 1.86 times as many instructions. Allocation
for either workload went from 2,097,160 bytes
directly to 4,200,528 with eight domains.

All rounds are included. At the start of the Mac
trial the Photos background process was using
about three quarters of one CPU. Treat small
differences near parity with caution.

## Reproduce

Read the individual observations.

- build-cinema · [Mac](data/build-cinema-mac.json) · [Linux](data/build-cinema-linux.json)
- cinema · [Mac](data/cinema-mac.json) · [Linux](data/cinema-linux.json)
- offscreen · [Mac](data/offscreen-mac.json) · [Linux](data/offscreen-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build cinema --run cinema offscreen
```

For fresh measurements, start at the root of the measured
commit, `9bf12818`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-cinema.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-cinema-$host.json" --program cinema --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/cinema-$host.json" --program cinema \
  --pair offscreen "$out/offscreen-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
