# What if both settings are bad?

[The ticket module](../../examples/tickets/) checks whether
every ticket can advance. A rejected batch returns
`None` even with invalid settings. Once the input passes,
the initializer checks the worker count before the grain.
[See all four outcomes](../../GUIDE.md#which-error-comes-first).

Give each worker more tickets at once. At two, four
and eight domains, chunks of 1,024 beat chunks of 16
in every pair on both hosts. The direct map still
finished first in every comparison against two or
more domains.

## One proof for many schedules

Measured [146adb49](https://github.com/querygraph/vox/commit/146adb493e7640b6e9256ebc1683608dab52290a)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Eight client claims and 24 scheduler claims cover
the direct operation, a fresh caller that supplies
`~jobs` and a pooled caller that supplies both
`~jobs` and `~grain`. A separate native test checks
the result or exception on arbitrary settings drawn
from a boundary set, including both signed limits.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | narrow | prove | 7.711 / 7.736 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | narrow | first build | 8.931 / 9.051 | 1.17 | 1.54 | 1.00 | 3.49 |
| Mac | narrow | repeat, 1 worker | 1.608 / 1.626 | 0.21 | 0.31 | 0.29 | 1.39 |
| Mac | narrow | repeat, 4 workers | 0.911 / 0.926 | 0.12 | 0.33 | 0.30 | 1.39 |
| Mac | narrow | verify | 0.333 / 0.337 | 0.04 | 0.07 | 0.21 | 0.28 |
| Linux VM | narrow | prove | 7.431 / 7.516 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | narrow | first build | 8.626 / 8.643 | 1.15 | 1.34 | 1.00 | — |
| Linux VM | narrow | repeat, 1 worker | 1.479 / 1.490 | 0.20 | 0.19 | 0.68 | — |
| Linux VM | narrow | repeat, 4 workers | 0.812 / 0.817 | 0.11 | 0.20 | 0.68 | — |
| Linux VM | narrow | verify | 0.290 / 0.298 | 0.04 | 0.04 | 0.19 | — |

The median proof took 7.736 s on the Mac and 7.516 s
in the guest. Four workers cut repeat build time from
1.626 to 0.926 s and from 1.490 to 0.817 s. CPU costs
rose slightly and the rounded Mac instruction ratios
were identical. Verifying saved evidence took 0.337 s
and 0.298 s respectively.

## Vary just the grain

[The driver](tickets_run.ml) prepares 262,144 valid
tickets and expected results using 64-bit arithmetic.
Every measured call validates the complete snapshot,
increments every ticket and compares all outputs.
The direct driver always calls `Tickets.direct`.

The other driver calls `Tickets.next` with an existing
pool and requests eight domains. Each run sets a
capacity. Two different arguments to the same checked
function change how much work gets claimed at a time.

- `narrow` uses 16 tickets per chunk and has 16,384 chunks.
- `wide` uses 1,024 tickets per chunk and has 256 chunks.

The allocation measurement includes pool setup and one
batch. The timed calls reuse the pool. Both use the
same executable and checks. At capacity one the runtime
can process everything inline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | narrow | direct | 2.819 / 2.913 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | narrow | 1 | 2.907 / 2.945 | 1.00× | 1.00 | 14.3 | 2.001 | 1.13 |
| Mac | narrow | 2 | 5.569 / 5.803 | 0.50× | 3.06 | 36.7 | 4.002 | 1.71 |
| Mac | narrow | 4 | 4.834 / 5.023 | 0.58× | 3.91 | 42.1 | 4.003 | 1.72 |
| Mac | narrow | 8 | 4.477 / 4.780 | 0.61× | 5.35 | 47.8 | 4.006 | 1.80 |
| Mac | wide | direct | 2.795 / 2.844 | 1.00× | 1.00 | 14.2 | 2.000 | 1.00 |
| Mac | wide | 1 | 2.926 / 2.958 | 0.96× | 1.04 | 14.3 | 2.001 | 1.13 |
| Mac | wide | 2 | 3.748 / 4.034 | 0.73× | 1.82 | 33.7 | 4.002 | 1.69 |
| Mac | wide | 4 | 3.483 / 3.765 | 0.75× | 2.12 | 47.1 | 4.003 | 1.74 |
| Mac | wide | 8 | 3.671 / 3.955 | 0.72× | 2.67 | 54.7 | 4.006 | 1.83 |
| Linux VM | narrow | direct | 2.517 / 2.570 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | narrow | 1 | 2.710 / 2.766 | 0.93× | 1.08 | 16.4 | 2.001 | — |
| Linux VM | narrow | 2 | 5.491 / 5.706 | 0.45× | 3.41 | 24.7 | 4.002 | — |
| Linux VM | narrow | 4 | 5.519 / 5.752 | 0.45× | 4.97 | 29.8 | 4.003 | — |
| Linux VM | narrow | 8 | 6.847 / 7.080 | 0.36× | 7.99 | 32.9 | 4.006 | — |
| Linux VM | wide | direct | 2.498 / 2.556 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | wide | 1 | 2.748 / 2.771 | 0.91× | 1.09 | 16.5 | 2.001 | — |
| Linux VM | wide | 2 | 3.835 / 4.032 | 0.63× | 2.08 | 26.5 | 4.002 | — |
| Linux VM | wide | 4 | 4.226 / 4.571 | 0.56× | 2.95 | 32.6 | 4.003 | — |
| Linux VM | wide | 8 | 5.810 / 6.218 | 0.42× | 4.93 | 32.6 | 4.006 | — |

At two domains the ratios of narrow to wide time
were 1.438 on the Mac and 1.422 in the guest. The
advantage narrowed as the domain limit rose. At eight
domains a switch to the larger grain saved 18% on the
Mac and 15% in the guest by paired time. Running the
direct control twice gave ratios of 1.023 and 1.007.

At eight domains the smaller grain used 2.05 times
the CPU time on the Mac and 1.65 times in the guest.
The Mac retired about 1% fewer instructions with the
smaller grain. Counting instructions alone would miss
the cost of coordinating these short chunks.

Both grains allocated exactly the same number of bytes
at each capacity. At eight domains the allocation test
recorded 4,200,656 bytes including pool setup, against
2,097,176 bytes directly. With larger chunks the median
peak rose from 47.8 to 54.7 MiB on the Mac and stayed
near 33 MiB in the guest.

The validator and output comparison are sequential.
After those two passes the only calculation to divide
among workers is an increment per ticket. This workload
shows a gain from tuning the schedule within the pool.
It gives no reason to parallelize that increment alone.

## Reproduce

Read the individual observations.

- build-narrow · [Mac](data/build-narrow-mac.json) · [Linux](data/build-narrow-linux.json)
- narrow · [Mac](data/narrow-mac.json) · [Linux](data/narrow-linux.json)
- wide · [Mac](data/wide-mac.json) · [Linux](data/wide-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build narrow --run narrow wide
```

For fresh measurements, start at the root of the measured
commit, `146adb49`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-narrow.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-narrow-$host.json" --program narrow --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/narrow-$host.json" --program narrow \
  --pair wide "$out/wide-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
