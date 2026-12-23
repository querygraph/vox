# Who owns the next word?

The first character in a worker's range may continue a
word in the preceding range. To find out, the worker reads
one extra input character. Only that worker may write the
flag at its starting position.

Two workers sharing one result array beat collecting
individual flags in all twelve pairs on both hosts.
The direct map still won every comparison against
two, four or eight domains.

## Checking the last position

Measured [690450d7](https://github.com/querygraph/vox/commit/690450d7fa4eff3d4205626100434e9a8e79f55f)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

[The three functions](../../examples/words/words.ml) use
one rule for all positions, including the first and the
last. One program claim checks the predicate, three check
the functions, and 30 check the scheduler. The native
link set includes the range adapter. [See how to link it
and replay a bad edit](../../GUIDE.md#can-two-workers-fill-the-same-array).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | slices | prove | 8.358 / 8.542 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | slices | first build | 9.719 / 9.857 | 1.15 | 1.53 | 1.00 | 3.52 |
| Mac | slices | repeat, 1 worker | 1.643 / 1.672 | 0.20 | 0.31 | 0.30 | 1.40 |
| Mac | slices | repeat, 4 workers | 0.913 / 0.931 | 0.11 | 0.32 | 0.31 | 1.40 |
| Mac | slices | verify | 0.320 / 0.327 | 0.04 | 0.07 | 0.18 | 0.26 |
| Linux VM | slices | prove | 8.601 / 8.634 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | slices | first build | 9.866 / 9.902 | 1.15 | 1.33 | 1.00 | — |
| Linux VM | slices | repeat, 1 worker | 1.610 / 1.619 | 0.19 | 0.18 | 0.68 | — |
| Linux VM | slices | repeat, 4 workers | 0.894 / 0.906 | 0.10 | 0.19 | 0.68 | — |
| Linux VM | slices | verify | 0.312 / 0.318 | 0.04 | 0.04 | 0.17 | — |

Proving all 34 claims took a median 8.542 seconds on
the Mac and 8.634 in the Linux guest. Building an empty
store added about 1.3 seconds to each measurement.
A repeat build with four workers took less than a second.
Checking the saved files offline took about 0.32 seconds
on each host.

## A single array under construction

[The driver](word_boundaries.ml) uses 262,144 characters.
A separate pass remembers whether the last character was
a space. The timed loop checks the length and compares all
positions with that answer on each batch.

- Both direct rows use the same immutable map.
- `slices` marks words in a private array using ranges
  of 256, waits for 1,024 unit results and takes one
  immutable copy.
- `items` asks the parallel initializer to collect one
  return value per character, also with a grain of 256.

Both parallel workers use an existing pool. Compare them
at the same domain count. At one domain the initializer
can return an immutable array directly. The range loop
still fills a private array, then copies it.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | slices | direct | 2.961 / 3.057 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | slices | 1 | 2.982 / 3.111 | 0.98× | 1.02 | 14.3 | 4.009 | 0.92 |
| Mac | slices | 2 | 3.243 / 3.405 | 0.90× | 1.31 | 38.9 | 4.017 | 0.95 |
| Mac | slices | 4 | 3.231 / 3.476 | 0.88× | 1.52 | 49.4 | 4.019 | 0.97 |
| Mac | slices | 8 | 3.591 / 3.773 | 0.81× | 2.13 | 50.3 | 4.022 | 1.03 |
| Mac | items | direct | 2.930 / 3.034 | 1.00× | 1.00 | 14.3 | 2.000 | 1.00 |
| Mac | items | 1 | 3.024 / 3.116 | 0.97× | 1.03 | 14.3 | 2.001 | 0.96 |
| Mac | items | 2 | 3.877 / 4.074 | 0.76× | 1.81 | 36.7 | 4.002 | 1.46 |
| Mac | items | 4 | 3.304 / 3.662 | 0.84× | 2.03 | 45.2 | 4.003 | 1.49 |
| Mac | items | 8 | 3.678 / 3.887 | 0.79× | 2.66 | 52.9 | 4.006 | 1.57 |
| Linux VM | slices | direct | 3.067 / 3.150 | 1.00× | 1.00 | 16.4 | 2.000 | — |
| Linux VM | slices | 1 | 3.414 / 3.502 | 0.90× | 1.11 | 18.3 | 4.009 | — |
| Linux VM | slices | 2 | 3.382 / 3.705 | 0.86× | 1.40 | 24.7 | 4.017 | — |
| Linux VM | slices | 4 | 4.375 / 4.647 | 0.67× | 2.22 | 26.8 | 4.019 | — |
| Linux VM | slices | 8 | 6.871 / 7.334 | 0.42× | 4.77 | 26.4 | 4.022 | — |
| Linux VM | items | direct | 3.071 / 3.179 | 1.00× | 1.00 | 16.5 | 2.000 | — |
| Linux VM | items | 1 | 2.914 / 3.014 | 1.06× | 0.95 | 16.4 | 2.001 | — |
| Linux VM | items | 2 | 4.323 / 4.468 | 0.71× | 1.93 | 26.6 | 4.002 | — |
| Linux VM | items | 4 | 4.830 / 5.011 | 0.63× | 2.80 | 28.8 | 4.003 | — |
| Linux VM | items | 8 | 6.986 / 7.284 | 0.43× | 5.08 | 35.1 | 4.006 | — |

The direct map allocated 2,097,200 bytes per batch. At
two domains both parallel versions allocated a little
over 4 MiB. The range workers saved time even though
they allocated 16,464 bytes more. The paired median of
range time divided by item time was 0.820 on the Mac and
0.826 on Linux. At four domains the ratios were 0.970
and 0.917. At eight the guest split five wins to seven.

The eight-domain range version used 2.13 times as much
CPU time as the direct map on the Mac and 4.77 times
as much in the guest. The Mac retired only 3% more
instructions than the direct map. Its item version
retired 57% more. Guest instruction counts are unavailable.

The one-domain initializer on Linux beat its direct map
in all twelve pairs while allocating just 600 extra bytes.
It avoided the private array and final copy. That result
does not show a gain from splitting the input. Each flag
here needs only one or two reads and a Boolean test.

## Reproduce

Read the individual observations.

- build-slices · [Mac](data/build-slices-mac.json) · [Linux](data/build-slices-linux.json)
- slices · [Mac](data/slices-mac.json) · [Linux](data/slices-linux.json)
- items · [Mac](data/items-mac.json) · [Linux](data/items-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build slices --run slices items
```

For fresh measurements, start at the root of the measured
commit, `690450d7`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-slices.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-slices-$host.json" --program slices --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/slices-$host.json" --program slices \
  --pair items "$out/items-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
