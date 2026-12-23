# Can a pattern save an allocation?

The [parcel operation](../../examples/parcel/) uses an alias to
return an already stamped value. A parcel without a stamp needs
an update. Do the two paths allocate differently in native code?

Reusing the stamped parcels saved exactly 6 MiB per batch
on both systems. On eight Mac domains this case ran 5.10×
as fast as its own direct loop. At the same capacity in
the busy guest, both jobs were slower than direct execution.

## From the compiler to the proof

Measured [79d3a8b3](https://github.com/querygraph/vox/commit/79d3a8b3cc8ce5b3b8afa0c3717b79da2291753c)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

The model expands the two office patterns in source order and
uses one body for the shared branch of the nested match. Two
automatic proofs and three hand laws cover the program. They
constrain values. Whether the executable reuses the original
block is a separate question for the client.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | marked | prove | 8.902 / 10.024 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | marked | first build | 10.617 / 11.804 | 1.15 | 1.35 | 1.31 | 3.67 |
| Mac | marked | repeat, 1 worker | 2.000 / 2.389 | 0.22 | 0.21 | 0.72 | 1.50 |
| Mac | marked | repeat, 4 workers | 1.057 / 1.214 | 0.12 | 0.22 | 0.76 | 1.50 |
| Mac | marked | verify | 0.350 / 0.417 | 0.04 | 0.04 | 0.34 | 0.24 |
| Linux VM | marked | prove | 9.681 / 10.987 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | marked | first build | 12.400 / 13.285 | 1.23 | 1.28 | 1.00 | — |
| Linux VM | marked | repeat, 1 worker | 2.229 / 2.339 | 0.22 | 0.16 | 1.00 | — |
| Linux VM | marked | repeat, 4 workers | 1.451 / 1.588 | 0.14 | 0.16 | 1.00 | — |
| Linux VM | marked | verify | 0.355 / 0.383 | 0.04 | 0.03 | 0.19 | — |

The same proof covers both constructor layouts and both
stamp values. Proving from scratch took a median 10.024 s
on Mac and 10.987 s in the guest. Four-worker rebuilds took
1.214 s and 1.588 s. Offline verification took 0.417 s
and 0.383 s.

## A batch with the same destinations

The [native driver](letters.ml) prepares 1,024 lists, each with
256 nonempty parcels. Alternate the two offices. Position
determines the address. Return every address, in order, with
a stamp and the correct office. Check all three fields of the
result, including the orientation of each constructor.

- `marked` receives parcels with stamps. The alias can return
  each existing value. The function still builds a list spine.
- `fresh` receives the same sequence without stamps. It needs
  an updated parcel at each position as well as the list.

Aurox 0.5.0 supplies a reusable worker pool. Assign eight lists
at a time. The operation on a list is checked. Its parallel
client and position checker run as ordinary native code.
Time the two workloads in alternating order in the same build.
Speed is relative to the direct run of the same workload.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | marked | direct | 3.721 / 3.911 | 1.00× | 1.00 | 22.5 | 6.008 | 1.00 |
| Mac | marked | 1 | 3.743 / 3.892 | 1.01× | 0.99 | 22.5 | 6.008 | 1.00 |
| Mac | marked | 2 | 1.989 / 2.125 | 1.84× | 1.07 | 31.2 | 6.033 | 1.22 |
| Mac | marked | 4 | 1.146 / 1.207 | 3.29× | 1.15 | 43.5 | 6.034 | 1.65 |
| Mac | marked | 8 | 0.737 / 0.781 | 5.10× | 1.36 | 54.7 | 6.037 | 2.34 |
| Mac | fresh | direct | 4.292 / 4.459 | 1.00× | 1.00 | 22.6 | 12.008 | 1.00 |
| Mac | fresh | 1 | 4.345 / 4.460 | 1.00× | 1.00 | 22.6 | 12.008 | 1.00 |
| Mac | fresh | 2 | 2.361 / 2.490 | 1.78× | 1.11 | 31.3 | 12.033 | 1.13 |
| Mac | fresh | 4 | 1.360 / 1.462 | 3.07× | 1.25 | 45.8 | 12.034 | 1.34 |
| Mac | fresh | 8 | 1.003 / 1.059 | 4.15× | 1.71 | 65.4 | 12.037 | 1.78 |
| Linux VM | marked | direct | 4.417 / 4.880 | 1.00× | 1.00 | 24.6 | 6.008 | — |
| Linux VM | marked | 1 | 4.344 / 4.702 | 1.04× | 1.01 | 24.6 | 6.008 | — |
| Linux VM | marked | 2 | 3.815 / 4.551 | 1.08× | 1.16 | 33.0 | 6.033 | — |
| Linux VM | marked | 4 | 3.811 / 4.468 | 1.10× | 1.37 | 45.4 | 6.034 | — |
| Linux VM | marked | 8 | 5.031 / 6.251 | 0.79× | 1.68 | 58.8 | 6.037 | — |
| Linux VM | fresh | direct | 5.123 / 5.635 | 1.00× | 1.00 | 24.6 | 12.008 | — |
| Linux VM | fresh | 1 | 5.084 / 5.507 | 0.99× | 1.00 | 24.7 | 12.008 | — |
| Linux VM | fresh | 2 | 4.019 / 5.291 | 1.03× | 1.16 | 33.1 | 12.033 | — |
| Linux VM | fresh | 4 | 4.812 / 5.397 | 1.04× | 1.34 | 47.3 | 12.034 | — |
| Linux VM | fresh | 8 | 5.821 / 7.145 | 0.79× | 1.74 | 67.4 | 12.037 | — |

Each new parcel occupies three words including the header.
The allocation difference was 262,144 × 24 bytes at every
capacity. Both jobs also allocate a fresh list cell for
each parcel. Reusing a parcel saves the inner allocation.

On the Mac, each job beat its direct loop in all twelve
rounds at two, four and eight domains. At eight domains
stamping fresh parcels gave a 4.15× speedup at 1.71 times
the CPU time. With existing stamps, CPU time was 1.36 times
direct and the instruction ratio was 2.34. In all twelve
pairs the already stamped job finished first.

The guest shared the machine with other work. Four domains
gave 1.10× for marked parcels and 1.04× for fresh ones.
At eight domains each won only one of twelve pairs against
its own direct loop. We would test the number of available
cores under the expected load before choosing a pool size.

## Reproduce

Read the individual observations.

- build-marked · [Mac](data/build-marked-mac.json) · [Linux](data/build-marked-linux.json)
- marked · [Mac](data/marked-mac.json) · [Linux](data/marked-linux.json)
- fresh · [Mac](data/fresh-mac.json) · [Linux](data/fresh-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build marked --run marked fresh
```

For fresh measurements, start at the root of the measured
commit, `79d3a8b3`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-marked.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-marked-$host.json" --program marked --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/marked-$host.json" --program marked \
  --pair fresh "$out/fresh-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
