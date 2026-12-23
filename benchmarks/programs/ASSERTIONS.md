# Can I verify the assertions already in my code?

[The levels module](../../examples/levels/) contains just three
ordinary functions. It has neither attributes nor a companion
file. [The Guide](../../GUIDE.md#can-vox-check-my-assertions)
shows how a single changed constant makes one assertion fail
only in a worker.

Both operations allocated exactly the same number of bytes
at every capacity. At eight domains the median paired times
differed by less than 2% on each host. A direct loop finished
much sooner for both operations.

## From source to a checked object

Measured [3a852359](https://github.com/querygraph/vox/commit/3a85235910433001b5f22d1310976b482b8ab0b5)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The evidence covers scalar clamping and both clients of the
same pool interface. It includes the scheduler claims. Vox
establishes the checks in the source. Native compilation uses
the usual flags and keeps the assertions enabled.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | light | prove | 8.714 / 9.171 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | light | first build | 10.516 / 10.596 | 1.15 | 1.29 | 1.40 | 3.59 |
| Mac | light | repeat, 1 worker | 1.792 / 1.802 | 0.20 | 0.17 | 0.71 | 1.46 |
| Mac | light | repeat, 4 workers | 0.997 / 1.011 | 0.11 | 0.18 | 0.73 | 1.46 |
| Mac | light | verify | 0.352 / 0.360 | 0.04 | 0.04 | 0.38 | 0.26 |
| Linux VM | light | prove | 9.067 / 9.199 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | light | first build | 10.710 / 11.018 | 1.19 | 1.23 | 1.00 | — |
| Linux VM | light | repeat, 1 worker | 1.897 / 1.916 | 0.21 | 0.13 | 1.00 | — |
| Linux VM | light | repeat, 4 workers | 1.049 / 1.138 | 0.12 | 0.14 | 1.00 | — |
| Linux VM | light | verify | 0.330 / 0.341 | 0.04 | 0.02 | 0.22 | — |

The kernels check that evaluating each assertion is safe and
that the condition is true when reached. Changing the worker
to return the original level preserved its range assertion.
Requiring the complement exposed the mistake in a native
run. Try the [test](../../examples/levels/test.t).

The fresh proof took a median 9.171 s on Mac and 9.199 s in
the guest. With four workers an unchanged build took 1.011 s
and 1.138 s. The offline checks took 0.360 s and 0.341 s.

## Clamp a level or return its complement

[The driver](brightness.ml) prepares 262,144 integers including
both machine extremes. It computes reference answers using
`Int.min` and `Int.max` outside the measurement.

- `light` limits the input to the interval from zero to 100.
- `dark` subtracts the clamped value from 100 and also checks
  the bound on the result.

The direct loop maps over the immutable input. Both parallel
calls request eight jobs with a grain of 256 and reuse a pool
for steady batches. Each run compares every output cell with
its reference. Compare each operation with its own baseline.
These measurements include the comparison and cannot isolate
the cost of one assertion.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | light | direct | 3.210 / 3.263 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | light | 1 | 3.446 / 3.522 | 0.92× | 1.09 | 14.3 | 2.001 | 1.01 |
| Mac | light | 2 | 11.449 / 12.277 | 0.27× | 5.37 | 66.8 | 8.002 | 4.91 |
| Mac | light | 4 | 8.695 / 8.908 | 0.37× | 5.44 | 84.2 | 8.003 | 4.55 |
| Mac | light | 8 | 7.944 / 8.142 | 0.40× | 6.57 | 85.5 | 8.006 | 4.65 |
| Mac | dark | direct | 3.211 / 3.322 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | dark | 1 | 3.626 / 3.716 | 0.89× | 1.12 | 14.3 | 2.001 | 1.00 |
| Mac | dark | 2 | 11.220 / 12.249 | 0.26× | 5.38 | 60.7 | 8.002 | 4.68 |
| Mac | dark | 4 | 8.363 / 8.850 | 0.37× | 5.39 | 83.0 | 8.003 | 4.36 |
| Mac | dark | 8 | 7.915 / 8.185 | 0.41× | 6.44 | 82.7 | 8.006 | 4.47 |
| Linux VM | light | direct | 3.252 / 3.391 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | light | 1 | 3.098 / 3.244 | 1.05× | 0.96 | 16.4 | 2.001 | — |
| Linux VM | light | 2 | 11.877 / 12.641 | 0.27× | 5.22 | 38.5 | 8.002 | — |
| Linux VM | light | 4 | 13.232 / 15.011 | 0.23× | 7.30 | 52.2 | 8.003 | — |
| Linux VM | light | 8 | 13.809 / 17.512 | 0.19× | 9.26 | 64.5 | 8.006 | — |
| Linux VM | dark | direct | 3.328 / 3.475 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | dark | 1 | 3.353 / 3.483 | 0.99× | 1.01 | 16.5 | 2.001 | — |
| Linux VM | dark | 2 | 11.640 / 12.444 | 0.28× | 5.09 | 38.6 | 8.002 | — |
| Linux VM | dark | 4 | 13.560 / 14.730 | 0.23× | 6.93 | 52.5 | 8.003 | — |
| Linux VM | dark | 8 | 14.581 / 17.562 | 0.20× | 9.06 | 63.2 | 8.006 | — |

Each direct call allocated 2,097,232 bytes per batch.
The eight-domain figure was 8,394,864 bytes for either
operation. The extra subtraction and assertion did not
add a heap allocation here.

At eight domains `light` beat `dark` in seven of twelve
pairs on each system. The median ratio of their times
was 0.998 on Mac and 0.987 in the guest. Each job won
some rounds. The data give us little reason to expect
a repeatable difference of that size.

Both direct loops beat every multiple-domain run in
the same round. On Mac, eight domains took 6.57 and 6.44
times as much CPU time as the corresponding direct loops.
Instruction ratios were 4.65 and 4.47. On Linux the CPU
ratios were 9.26 and 9.06. We would use a direct loop
for this amount of work per element and keep the tests
that distinguish the two results.

## Reproduce

Read the individual observations.

- build-light · [Mac](data/build-light-mac.json) · [Linux](data/build-light-linux.json)
- light · [Mac](data/light-mac.json) · [Linux](data/light-linux.json)
- dark · [Mac](data/dark-mac.json) · [Linux](data/dark-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build light --run light dark
```

For fresh measurements, start at the root of the measured
commit, `3a852359`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-light.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-light-$host.json" --program light --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/light-$host.json" --program light \
  --pair dark "$out/dark-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
