# Can subtraction turn black to white?

[The camera](../../examples/exposure/) subtracts a black
level and clips each result to a byte. If you subtract
before checking for black, a reading of `min_int` and a
black level of 1 give white. [Try the mistake](../../GUIDE.md#can-i-fill-a-private-array-safely).

The map won all twelve eight-domain pairs on both
systems and allocated about half as much. The private
loop won eleven of twelve direct comparisons on the
Mac. The copy has a measurable space cost even when
the loop finishes sooner.

## One contract on two implementations

Measured [724c88d6](https://github.com/querygraph/vox/commit/724c88d68321c21d57c86df05b170a95ae38870c)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Six claims include a public rule for each position in
both implementations. One proof covers every prefix of a
mutable fill and the final copy. The second uses the
direct traversal rule. Both builds work without Aurox at
run time. An independent compilation with no proof tools
reproduced the same native objects.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | develop | prove | 6.339 / 6.491 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | develop | first build | 7.842 / 7.949 | 1.23 | 1.37 | 1.36 | 3.81 |
| Mac | develop | repeat, 1 worker | 1.777 / 1.825 | 0.28 | 0.21 | 0.73 | 1.54 |
| Mac | develop | repeat, 4 workers | 1.002 / 1.014 | 0.16 | 0.22 | 0.74 | 1.54 |
| Mac | develop | verify | 0.344 / 0.358 | 0.05 | 0.05 | 0.43 | 0.27 |
| Linux VM | develop | prove | 6.551 / 6.921 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | develop | first build | 7.964 / 8.972 | 1.27 | 1.36 | 1.00 | — |
| Linux VM | develop | repeat, 1 worker | 1.908 / 2.060 | 0.29 | 0.17 | 1.00 | — |
| Linux VM | develop | repeat, 4 workers | 1.045 / 1.096 | 0.16 | 0.18 | 1.00 | — |
| Linux VM | develop | verify | 0.403 / 0.418 | 0.06 | 0.04 | 0.22 | — |

The six claims took 6.339 s at best and 6.491 s at
the median on the Mac. The corresponding guest times
were 6.551 and 6.921 s. On a repeat build four workers
brought the median down from 1.825 to 1.014 s on the
Mac and from 2.060 to 1.096 s on Linux. Verification
alone took 0.358 and 0.418 s at the median.

## A quarter of a million pixels

[The driver](exposure.ml) uses 256 rows of 1,024 pixels,
one for each legal black level. Each row contains both
signed limits. The reference calculation subtracts in
a wider integer and then clips. We prepare expected
values before timing.

- `develop` fills a private array and makes an immutable copy.
- `expose` maps the same function over the immutable input.

For each row, the measured call checks the calibration,
calculates all values and compares every pixel with the
prepared result. The driver owns the outer schedule.
It uses `Iarray.init` directly or the measured revision
of Aurox at a grain of four rows, inline at one domain
and pooled at higher capacities. Each row runs in order.
The proofs concern the functions on one row.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | develop | direct | 2.233 / 2.316 | 1.00× | 1.00 | 11.7 | 4.006 | 1.00 |
| Mac | develop | 1 | 2.219 / 2.293 | 1.01× | 0.99 | 11.7 | 4.006 | 1.00 |
| Mac | develop | 2 | 1.200 / 1.343 | 1.75× | 1.12 | 29.4 | 4.009 | 0.90 |
| Mac | develop | 4 | 0.887 / 1.062 | 2.18× | 1.66 | 52.3 | 4.011 | 0.90 |
| Mac | develop | 8 | 0.659 / 0.694 | 3.39× | 2.11 | 65.4 | 4.014 | 1.00 |
| Mac | expose | direct | 2.598 / 2.696 | 1.00× | 1.00 | 11.7 | 2.012 | 1.00 |
| Mac | expose | 1 | 2.571 / 2.662 | 1.00× | 1.00 | 11.7 | 2.012 | 1.00 |
| Mac | expose | 2 | 1.443 / 1.517 | 1.78× | 1.11 | 23.7 | 2.015 | 0.98 |
| Mac | expose | 4 | 0.899 / 0.946 | 2.83× | 1.37 | 38.3 | 2.017 | 1.00 |
| Mac | expose | 8 | 0.546 / 0.587 | 4.55× | 1.60 | 42.6 | 2.020 | 1.07 |
| Linux VM | develop | direct | 3.095 / 3.227 | 1.00× | 1.00 | 13.2 | 4.006 | — |
| Linux VM | develop | 1 | 3.121 / 3.238 | 1.02× | 0.98 | 13.2 | 4.006 | — |
| Linux VM | develop | 2 | 1.748 / 1.888 | 1.74× | 1.07 | 21.9 | 4.009 | — |
| Linux VM | develop | 4 | 1.377 / 1.575 | 2.06× | 1.54 | 44.5 | 4.011 | — |
| Linux VM | develop | 8 | 1.744 / 1.927 | 1.71× | 2.50 | 65.2 | 4.014 | — |
| Linux VM | expose | direct | 2.955 / 3.072 | 1.00× | 1.00 | 13.2 | 2.012 | — |
| Linux VM | expose | 1 | 2.995 / 3.127 | 0.98× | 1.02 | 13.2 | 2.012 | — |
| Linux VM | expose | 2 | 1.743 / 1.882 | 1.62× | 1.17 | 22.1 | 2.015 | — |
| Linux VM | expose | 4 | 1.391 / 1.448 | 2.12× | 1.54 | 35.8 | 2.017 | — |
| Linux VM | expose | 8 | 1.490 / 1.558 | 1.97× | 2.20 | 41.7 | 2.020 | — |

On the Mac, direct execution took 2.316 ms at the
median for the loop and 2.696 ms for the map. The
paired median of loop time divided by map time was
0.870. The loop was faster in ten of twelve pairs
at two domains and three at four.

At eight domains the Mac took 0.659 ms at best and
0.694 ms at the median for the loop. The map took
0.546 and 0.587 ms. The paired median ratio was
1.184. Against its own direct run, the loop reached
3.39× with 2.11 times the CPU time and about the
same instruction count. The map reached 4.55× with
1.60 times the CPU time and 1.07 times the instructions.

In the guest, four domains gave both implementations
their lowest medians. The loop took 1.377 ms at best
and 1.575 ms at the median. The map took 1.391 and
1.448 ms and won ten of twelve pairs. Both used
1.54 times their direct CPU time. At eight domains
the median loop to map time ratio was 1.213.

At eight domains each batch allocated 4,208,720
bytes for the loop and 2,117,712 for the map on
both hosts. Peak memory fell from 65.4 to 42.6 MiB
on the Mac and from 65.2 to 41.7 MiB in the guest.
These differences include the library implementations
and the copies they make. The check itself adds no
instructions to either native function.

## Reproduce

Read the individual observations.

- build-develop · [Mac](data/build-develop-mac.json) · [Linux](data/build-develop-linux.json)
- develop · [Mac](data/develop-mac.json) · [Linux](data/develop-linux.json)
- expose · [Mac](data/expose-mac.json) · [Linux](data/expose-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build develop --run develop expose
```

For fresh measurements, start at the root of the measured
commit, `724c88d6`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-develop.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-develop-$host.json" --program develop --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/develop-$host.json" --program develop \
  --pair expose "$out/expose-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
