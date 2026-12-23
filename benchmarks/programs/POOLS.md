# How much does reusing the workers save?

[The optional readings experiment](OPTIONS.md) began each
batch with fresh workers. [These entry points](../../examples/pools/)
perform the same correction with fresh or reusable workers.
[The Guide](../../GUIDE.md#what-happens-in-the-next-batch)
reuses the proof of the fresh version to check the other one.

Retaining the workers won 143 of 144 paired comparisons
at two, four or eight domains. The direct loop still beat
both schedules every time at those capacities. These two
operations are cheap enough to do in the caller.

## From source to a checked object

Measured [ecfd3981](https://github.com/querygraph/vox/commit/ecfd3981d2928c62bec2073d0b52dd8623347834)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

This build checks six claims about the module and 24 about
the scheduler, including the mailbox and restart proofs.
The companion supplies two of the six client proofs.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | batches | prove | 9.993 / 10.378 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | batches | first build | 11.486 / 12.070 | 1.19 | 1.36 | 1.51 | 3.73 |
| Mac | batches | repeat, 1 worker | 2.002 / 2.030 | 0.19 | 0.17 | 0.47 | 1.49 |
| Mac | batches | repeat, 4 workers | 1.134 / 1.189 | 0.12 | 0.20 | 0.64 | 1.50 |
| Mac | batches | verify | 0.369 / 0.380 | 0.04 | 0.04 | 0.27 | 0.26 |
| Linux VM | batches | prove | 10.005 / 10.259 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | batches | first build | 12.333 / 12.761 | 1.24 | 1.31 | 1.08 | — |
| Linux VM | batches | repeat, 1 worker | 2.419 / 2.468 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | batches | repeat, 4 workers | 1.497 / 1.566 | 0.15 | 0.17 | 1.00 | — |
| Linux VM | batches | verify | 0.372 / 0.399 | 0.04 | 0.02 | 0.31 | — |

The fresh proof took a median 10.378 s on the Mac and
10.259 s in the guest. Checking unchanged inputs with
four workers took 1.189 s and 1.566 s respectively. Offline
verification of the local evidence took under 0.4 s at
the median on each host.

## Keep the callback and change the worker lifetime

[The client](reuse.ml) constructs 262,144 optional readings.
Each group of sixteen includes three missing readings, one
`min_int`, one `max_int` and eleven ordinary integers.
Every timed batch includes the check of the complete result.

| What the callback returns | Fresh | Reused |
| --- | --- | --- |
| A corrected reading or `None` | `batches` | `reuse` |
| A Boolean check on the answer | `control` | `recheck` |

Every checked call requests eight domains and a grain of
256. The harness varies available capacity. Within each pair
the same binary alternates between the two schedules at each
capacity. The direct run uses `Iarray.init`. It makes no
workers in either mode.

Fresh runs start and stop workers in each timed iteration.
The retained pool starts on the warm-up batch and joins
after the timed loop. [Allocation profiling](runner.ml)
includes setup, one cold batch and teardown in both modes.
The steady-state time and single-batch allocation therefore
answer different questions. Instructions cover the process.

The speed column compares each workload to its direct loop.
See the paired observations before drawing conclusions about
worker lifetime.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | batches | direct | 15.500 / 15.931 | 1.00× | 1.00 | 27.0 | 5.000 | 1.00 |
| Mac | batches | 1 | 16.030 / 16.320 | 0.98× | 1.02 | 28.0 | 5.000 | 1.00 |
| Mac | batches | 2 | 27.806 / 28.304 | 0.56× | 2.38 | 89.5 | 11.001 | 1.93 |
| Mac | batches | 4 | 25.228 / 25.783 | 0.62× | 2.59 | 89.2 | 11.002 | 1.94 |
| Mac | batches | 8 | 23.968 / 24.880 | 0.64× | 3.05 | 98.1 | 11.004 | 1.98 |
| Mac | reuse | direct | 15.267 / 16.035 | 1.00× | 1.00 | 27.0 | 5.000 | 1.00 |
| Mac | reuse | 1 | 15.807 / 16.346 | 0.98× | 1.02 | 31.1 | 5.001 | 1.00 |
| Mac | reuse | 2 | 25.197 / 26.394 | 0.60× | 2.21 | 91.6 | 11.002 | 1.88 |
| Mac | reuse | 4 | 19.508 / 20.075 | 0.80× | 2.13 | 94.5 | 11.003 | 1.83 |
| Mac | reuse | 8 | 17.873 / 18.205 | 0.88× | 2.44 | 91.3 | 11.006 | 1.99 |
| Mac | control | direct | 4.728 / 4.848 | 1.00× | 1.00 | 18.0 | 2.000 | 1.00 |
| Mac | control | 1 | 4.688 / 4.823 | 1.00× | 1.00 | 18.0 | 2.000 | 1.01 |
| Mac | control | 2 | 17.328 / 17.812 | 0.28× | 5.04 | 66.7 | 8.001 | 4.23 |
| Mac | control | 4 | 15.214 / 15.683 | 0.31× | 5.78 | 73.6 | 8.002 | 4.35 |
| Mac | control | 8 | 14.345 / 15.036 | 0.32× | 6.83 | 79.4 | 8.004 | 4.46 |
| Mac | recheck | direct | 4.683 / 4.877 | 1.00× | 1.00 | 18.0 | 2.000 | 1.00 |
| Mac | recheck | 1 | 4.726 / 4.845 | 1.01× | 0.99 | 18.0 | 2.001 | 1.01 |
| Mac | recheck | 2 | 14.287 / 16.343 | 0.30× | 4.56 | 71.5 | 8.002 | 3.91 |
| Mac | recheck | 4 | 10.542 / 10.995 | 0.44× | 4.32 | 80.2 | 8.003 | 3.59 |
| Mac | recheck | 8 | 9.526 / 10.213 | 0.49× | 5.15 | 84.9 | 8.006 | 3.82 |
| Linux VM | batches | direct | 14.625 / 15.128 | 1.00× | 1.00 | 29.1 | 5.000 | — |
| Linux VM | batches | 1 | 13.388 / 14.609 | 1.04× | 0.96 | 29.1 | 5.000 | — |
| Linux VM | batches | 2 | 25.903 / 26.647 | 0.56× | 2.40 | 54.2 | 11.001 | — |
| Linux VM | batches | 4 | 25.531 / 27.728 | 0.55× | 2.85 | 59.0 | 11.002 | — |
| Linux VM | batches | 8 | 29.037 / 29.667 | 0.51× | 3.29 | 64.4 | 11.004 | — |
| Linux VM | reuse | direct | 14.083 / 14.933 | 1.00× | 1.00 | 29.1 | 5.000 | — |
| Linux VM | reuse | 1 | 13.718 / 14.730 | 1.01× | 0.99 | 29.1 | 5.001 | — |
| Linux VM | reuse | 2 | 24.216 / 25.509 | 0.59× | 2.30 | 67.0 | 11.002 | — |
| Linux VM | reuse | 4 | 20.202 / 21.092 | 0.71× | 2.42 | 61.8 | 11.003 | — |
| Linux VM | reuse | 8 | 24.333 / 26.136 | 0.56× | 3.39 | 82.9 | 11.006 | — |
| Linux VM | control | direct | 4.012 / 4.368 | 1.00× | 1.00 | 20.1 | 2.000 | — |
| Linux VM | control | 1 | 4.329 / 4.521 | 0.97× | 1.03 | 20.1 | 2.000 | — |
| Linux VM | control | 2 | 15.248 / 16.274 | 0.27× | 5.19 | 32.3 | 8.001 | — |
| Linux VM | control | 4 | 14.767 / 15.804 | 0.28× | 6.27 | 30.6 | 8.002 | — |
| Linux VM | control | 8 | 16.679 / 18.147 | 0.24× | 7.34 | 33.5 | 8.004 | — |
| Linux VM | recheck | direct | 3.966 / 4.391 | 1.00× | 1.00 | 20.2 | 2.000 | — |
| Linux VM | recheck | 1 | 4.184 / 4.516 | 0.98× | 1.02 | 20.3 | 2.001 | — |
| Linux VM | recheck | 2 | 14.205 / 14.904 | 0.30× | 4.80 | 39.2 | 8.002 | — |
| Linux VM | recheck | 4 | 10.446 / 11.988 | 0.35× | 5.09 | 48.9 | 8.003 | — |
| Linux VM | recheck | 8 | 14.315 / 14.926 | 0.28× | 7.06 | 62.2 | 8.006 | — |

### Compare each pair directly

Divide the fresh time by the retained time in each round.
The entries give the median ratio and the number of times
the retained workers finished first out of twelve.

| System | Work | Two domains | Four | Eight |
| --- | --- | ---: | ---: | ---: |
| Mac | Correct | 1.068× · 12 | 1.295× · 12 | 1.362× · 12 |
| Mac | Check | 1.114× · 12 | 1.416× · 12 | 1.513× · 12 |
| Linux VM | Correct | 1.065× · 12 | 1.299× · 12 | 1.145× · 12 |
| Linux VM | Check | 1.085× · 12 | 1.322× · 11 | 1.201× · 12 |

The direct and inline pairs have no extra workers. Their
median ratios were all within 1.4% of one.

On the Mac at eight domains the median batch of corrections
fell from 24.880 to 18.205 ms. CPU use relative to the
direct loop fell from 3.05 to 2.44, while instructions
remained close to twice the direct count. The Linux guest
was fastest among the parallel runs at four retained
domains for both tasks. At eight, keeping the workers cut
elapsed time for corrections, but raised peak memory from
64.4 to 82.9 MiB.

Both schedules still reserve a slot per position and collect
the answers in order. A cold parallel batch on either host
allocated about 6 MiB more than the direct loop for each
operation. The two pool lifetimes differed by less than
2 KiB of allocation even at eight domains.

## Reproduce

Read the individual observations.

- build-batches · [Mac](data/build-batches-mac.json) · [Linux](data/build-batches-linux.json)
- batches · [Mac](data/batches-mac.json) · [Linux](data/batches-linux.json)
- reuse · [Mac](data/reuse-mac.json) · [Linux](data/reuse-linux.json)
- control · [Mac](data/control-mac.json) · [Linux](data/control-linux.json)
- recheck · [Mac](data/recheck-mac.json) · [Linux](data/recheck-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build batches --run batches reuse control recheck
```

For fresh measurements, start at the root of the measured
commit, `ecfd3981`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-batches.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-batches-$host.json" --program batches --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/batches-$host.json" --program batches \
  --pair reuse "$out/reuse-$host.json" --rounds 12 --runs 16
python3 -B benchmarks/programs/trees.py \
  "$out/control-$host.json" --program control \
  --pair recheck "$out/recheck-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
