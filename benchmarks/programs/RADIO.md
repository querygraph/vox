# Can I check the volume control alone?

[The program](../../examples/radio/radio.ml) accepts
one integer and prints a volume. It asks Vox to check
`limit` and whatever the proof needs. [Try the whole
program](../../GUIDE.md#can-i-check-one-function-in-an-existing-file).

The selected function and both helpers passed.
The rest of the file stayed in the executable. A
separate test used a file written at program startup
to check that verification itself never ran the
initializer.

## One selected function

Measured [e79ffe93](https://github.com/querygraph/vox/commit/e79ffe936af1759c207452d15fb788bba10957cb)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Three claims cover the helper, the Boolean predicate
and the result contract of `limit`. The compiler builds
the whole executable module. Its I/O and argument
handling are outside the proof.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | volume | prove | 4.915 / 4.979 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | volume | first build | 6.051 / 6.201 | 1.24 | 1.70 | 1.00 | 3.63 |
| Mac | volume | repeat, 1 worker | 1.608 / 1.628 | 0.33 | 0.41 | 0.29 | 1.48 |
| Mac | volume | repeat, 4 workers | 0.895 / 0.905 | 0.18 | 0.44 | 0.31 | 1.48 |
| Mac | volume | verify | 0.284 / 0.289 | 0.06 | 0.08 | 0.14 | 0.23 |
| Linux VM | volume | prove | 4.582 / 4.633 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | volume | first build | 5.656 / 5.704 | 1.23 | 1.53 | 1.00 | — |
| Linux VM | volume | repeat, 1 worker | 1.474 / 1.482 | 0.32 | 0.30 | 0.68 | — |
| Linux VM | volume | repeat, 4 workers | 0.777 / 0.793 | 0.17 | 0.32 | 0.68 | — |
| Linux VM | volume | verify | 0.241 / 0.246 | 0.05 | 0.05 | 0.14 | — |

Median proof times were 4.979 s on the Mac and
4.633 s in the guest. With four workers a repeat
build took 0.905 and 0.793 s. Compared with one
worker it used a little more CPU. The Mac instruction
ratios agreed to two decimal places. Verification
of saved evidence took 0.289 and 0.246 s.

## Give the dial two different jobs

[The driver](sound_levels.ml) prepares 262,144 requests
and computes the expected answer by taking the minimum
and maximum before timing. The program initializer has
no work with the benchmark's three arguments. The
timed loop calls `Radio.limit` at every position and
checks the result. Both measurements use the same
object and [batch driver](runner.ml).

- `volume` cycles through every in-range setting.
- `loud` mixes in-range, low and high requests, with
  the smallest and largest machine integers in every
  complete group of 257.

This comparison includes the cost of the checks and
the array of Boolean results. The timed batches reuse
workers. The allocation measurement includes startup.
The theorem concerns each scalar call. The measurement
uses an independent caller to exercise those calls.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | volume | direct | 2.290 / 2.337 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | volume | 1 | 2.664 / 2.765 | 0.85× | 1.18 | 14.3 | 2.000 | 1.11 |
| Mac | volume | 2 | 3.368 / 3.818 | 0.63× | 2.20 | 41.7 | 4.002 | 1.79 |
| Mac | volume | 4 | 2.908 / 3.287 | 0.71× | 2.42 | 42.1 | 4.003 | 1.81 |
| Mac | volume | 8 | 3.243 / 3.519 | 0.67× | 3.17 | 52.8 | 4.006 | 1.90 |
| Mac | loud | direct | 2.418 / 2.487 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | loud | 1 | 2.848 / 2.926 | 0.85× | 1.17 | 14.3 | 2.000 | 1.11 |
| Mac | loud | 2 | 3.638 / 3.972 | 0.63× | 2.21 | 36.7 | 4.002 | 1.77 |
| Mac | loud | 4 | 3.087 / 3.295 | 0.76× | 2.37 | 41.1 | 4.003 | 1.80 |
| Mac | loud | 8 | 3.434 / 3.585 | 0.70× | 3.17 | 51.9 | 4.006 | 1.90 |
| Linux VM | volume | direct | 1.961 / 2.004 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | volume | 1 | 2.265 / 2.383 | 0.85× | 1.18 | 16.4 | 2.000 | — |
| Linux VM | volume | 2 | 3.290 / 3.499 | 0.58× | 2.46 | 24.7 | 4.002 | — |
| Linux VM | volume | 4 | 3.583 / 4.200 | 0.48× | 3.60 | 32.7 | 4.003 | — |
| Linux VM | volume | 8 | 5.270 / 5.695 | 0.36× | 6.02 | 32.7 | 4.006 | — |
| Linux VM | loud | direct | 2.162 / 2.231 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | loud | 1 | 2.374 / 2.489 | 0.89× | 1.12 | 16.5 | 2.000 | — |
| Linux VM | loud | 2 | 3.403 / 3.622 | 0.61× | 2.33 | 26.5 | 4.002 | — |
| Linux VM | loud | 4 | 3.796 / 4.121 | 0.54× | 3.31 | 30.7 | 4.003 | — |
| Linux VM | loud | 8 | 5.439 / 5.711 | 0.39× | 5.70 | 31.8 | 4.006 | — |

The direct loop was quicker in all twelve pairs
against every capacity of two or more on both
systems. For in-range input the direct medians were
2.337 ms on the Mac and 2.004 ms in the guest. With
the two extremes and out-of-range requests included
they rose to 2.487 and 2.231 ms. In-range requests
finished sooner in 11 of 12 direct pairs on each host.

At eight domains the in-range batch used 3.17 times
the CPU of the direct one on the Mac and 6.02 times
in the guest. The Mac executed 1.90 times as many
instructions. The allocation test recorded 4,200,528
bytes at eight domains and 2,097,160 directly for
either input. The in-range batch peaked at 52.8 MiB
on the Mac and 32.7 MiB in the guest at eight domains.

All rounds are included. Photos used about one logical
CPU at the start on the Mac. A separate container
transfer overlapped the end of the guest run. The
last three in-range guest rounds at eight domains
took 9.22 to 11.95 ms, up from 5.27 to 5.91 ms in
the first nine. Treat small differences among pooled
runs as inconclusive.

## Reproduce

Read the individual observations.

- build-volume · [Mac](data/build-volume-mac.json) · [Linux](data/build-volume-linux.json)
- volume · [Mac](data/volume-mac.json) · [Linux](data/volume-linux.json)
- loud · [Mac](data/loud-mac.json) · [Linux](data/loud-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build volume --run volume loud
```

For fresh measurements, start at the root of the measured
commit, `e79ffe93`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-volume.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-volume-$host.json" --program volume --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/volume-$host.json" --program volume \
  --pair loud "$out/loud-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
