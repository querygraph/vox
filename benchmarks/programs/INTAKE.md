# What if the last reading is missing?

[The intake module](../../examples/intake/) validates the
input before calling a private function. Every array
makes a legal call. Only a complete one yields a result
inside `Some`. The empty input is complete.

Removing the final reading in each batch kept the cost
of checking the input and eliminated the work of making
and checking an output. The direct acceptance path took
5.95 times as long on the Mac and 8.96 times as long
in the VM in the median pair.

## From a public interface to a checked object

Measured [eb5279ae](https://github.com/querygraph/vox/commit/eb5279ae333cadd43a54d8dc4cccc2f8a00ff954)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Eight claims cover two validators, two conditions on
the outputs, both private workers and both public calls.
A new compilation without Vox reproduces the native
objects. [Try the public interface](../../GUIDE.md#can-i-hide-the-precondition).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | admit | prove | 5.122 / 5.270 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | admit | first build | 6.349 / 6.573 | 1.24 | 1.69 | 1.00 | 3.59 |
| Mac | admit | repeat, 1 worker | 1.606 / 1.694 | 0.32 | 0.41 | 0.33 | 1.45 |
| Mac | admit | repeat, 4 workers | 0.892 / 0.954 | 0.18 | 0.43 | 0.31 | 1.45 |
| Mac | admit | verify | 0.307 / 0.323 | 0.06 | 0.09 | 0.19 | 0.26 |
| Linux VM | admit | prove | 4.885 / 4.989 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | admit | first build | 6.065 / 6.195 | 1.24 | 1.54 | 1.00 | — |
| Linux VM | admit | repeat, 1 worker | 1.503 / 1.555 | 0.31 | 0.29 | 0.69 | — |
| Linux VM | admit | repeat, 4 workers | 0.823 / 0.842 | 0.17 | 0.31 | 0.69 | — |
| Linux VM | admit | verify | 0.273 / 0.275 | 0.06 | 0.05 | 0.17 | — |

The median proof took 5.270 s on the Mac and 4.989 s
in the guest. A repeat with four workers took 0.954
and 0.842 s. The Mac instruction counts for a repeat
were almost identical with one and four workers. A
check of the saved evidence took 0.323 and 0.275 s.

## Accept or reject 1,024 batches

[The benchmark](admission.ml) constructs 1,024 immutable
batches of 256 readings before the clock starts. Two
inputs force the very same validator in `Intake.collect`
to examine all 262,144 positions.

- `admit` supplies a reading at every position. The
  worker copies the values to new arrays. The driver
  checks every length and compares all returned readings
  to the original formula.
- `decline` removes just the final reading in every
  batch. The driver checks for `None`. The worker and
  the output comparison never run.

The difference includes making the results **and**
checking them. The direct driver visits every batch
with a single loop. A pooled driver distributes blocks
of eight batches. A single public call always runs
sequentially. The proof covers that call. Aurox supplies
the outer loop for the measurement.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | admit | direct | 2.085 / 2.104 | 1.00× | 1.00 | 16.9 | 2.031 | 1.00 |
| Mac | admit | 1 | 2.083 / 2.099 | 1.00× | 1.00 | 16.9 | 2.031 | 1.00 |
| Mac | admit | 2 | 1.188 / 1.231 | 1.74× | 1.13 | 24.7 | 2.041 | 1.18 |
| Mac | admit | 4 | 0.767 / 0.798 | 2.65× | 1.45 | 35.1 | 2.042 | 1.42 |
| Mac | admit | 8 | 0.511 / 0.524 | 4.06× | 1.79 | 43.0 | 2.045 | 1.91 |
| Mac | decline | direct | 0.351 / 0.355 | 1.00× | 1.00 | 14.9 | 0.008 | 1.00 |
| Mac | decline | 1 | 0.351 / 0.373 | 0.95× | 1.05 | 14.9 | 0.008 | 1.00 |
| Mac | decline | 2 | 0.208 / 0.219 | 1.65× | 1.16 | 15.3 | 0.017 | 1.35 |
| Mac | decline | 4 | 0.135 / 0.145 | 2.47× | 1.34 | 15.6 | 0.019 | 1.78 |
| Mac | decline | 8 | 0.108 / 0.117 | 3.04× | 1.74 | 16.2 | 0.022 | 2.61 |
| Linux VM | admit | direct | 1.642 / 1.680 | 1.00× | 1.00 | 18.5 | 2.031 | — |
| Linux VM | admit | 1 | 1.592 / 1.668 | 1.01× | 0.99 | 18.6 | 2.031 | — |
| Linux VM | admit | 2 | 1.045 / 1.077 | 1.56× | 1.23 | 25.7 | 2.041 | — |
| Linux VM | admit | 4 | 0.804 / 0.855 | 1.96× | 1.69 | 35.2 | 2.042 | — |
| Linux VM | admit | 8 | 0.848 / 0.903 | 1.83× | 2.38 | 43.4 | 2.045 | — |
| Linux VM | decline | direct | 0.181 / 0.187 | 1.00× | 1.00 | 16.4 | 0.008 | — |
| Linux VM | decline | 1 | 0.175 / 0.195 | 1.00× | 1.00 | 16.4 | 0.008 | — |
| Linux VM | decline | 2 | 0.150 / 0.176 | 1.08× | 1.49 | 16.6 | 0.017 | — |
| Linux VM | decline | 4 | 0.218 / 0.261 | 0.75× | 2.72 | 16.6 | 0.019 | — |
| Linux VM | decline | 8 | 0.578 / 0.623 | 0.31× | 5.41 | 17.0 | 0.022 | — |

The private copy only runs on a complete input. The
direct driver allocated 2,129,928 bytes on success and
8,200 on rejection across its 1,024 batches. The Mac
executed 2.13 times as many instructions on acceptance
in the median direct pair. This includes comparing every
value in the output.

The Mac handled accepted batches fastest at eight
domains. That gave a 4.06× speedup for 1.79 times the
CPU of direct execution. The same worker count sped
up rejections 3.04×. Peak memory at eight domains was
43.0 MiB for acceptance and 16.2 MiB for rejection.

In the guest, four domains had the lowest median for
acceptance. Two had the lowest for rejection. With
only the validation left to do, the eight-domain pool
spent 5.41 times the CPU of the direct loop and took
longer in all twelve pairs.

## Reproduce

Read the individual observations.

- build-admit · [Mac](data/build-admit-mac.json) · [Linux](data/build-admit-linux.json)
- admit · [Mac](data/admit-mac.json) · [Linux](data/admit-linux.json)
- decline · [Mac](data/decline-mac.json) · [Linux](data/decline-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build admit --run admit decline
```

For fresh measurements, start at the root of the measured
commit, `eb5279ae`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-admit.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-admit-$host.json" --program admit --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/admit-$host.json" --program admit \
  --pair decline "$out/decline-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
