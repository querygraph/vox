# All good or any bad?

[Validate a batch of frame sizes](../../examples/frames/frames.ml).
A size must be positive and no greater than the limit.
Check every frame or ask if any one fails. Both versions
stop as soon as they see a violation.

Checking that every frame fits took less time than
asking for a bad frame in every direct pair on both
hosts. Both forms tested exactly the same frames.
Both allocated the same number of bytes.

## Check the meaning of each test

Measured [2ebe0331](https://github.com/querygraph/vox/commit/2ebe0331de2c41af315695bb50102d33e9ed5cc4)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

There are five claims. The [public interface](../../examples/frames/frames.mli)
names a criterion for acceptance and another one for
rejection. Two rules, two decisions and one check for
missing sizes use a single verified object. Read about
[the empty input](../../GUIDE.md#can-i-accept-this-whole-batch).

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | ready | prove | 5.095 / 5.182 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | ready | first build | 6.367 / 6.437 | 1.25 | 1.69 | 1.01 | 3.62 |
| Mac | ready | repeat, 1 worker | 1.619 / 1.640 | 0.32 | 0.40 | 0.31 | 1.46 |
| Mac | ready | repeat, 4 workers | 0.907 / 0.920 | 0.18 | 0.43 | 0.31 | 1.46 |
| Mac | ready | verify | 0.301 / 0.307 | 0.06 | 0.09 | 0.16 | 0.25 |
| Linux VM | ready | prove | 4.887 / 4.954 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | ready | first build | 5.989 / 6.054 | 1.22 | 1.51 | 1.00 | — |
| Linux VM | ready | repeat, 1 worker | 1.500 / 1.510 | 0.30 | 0.29 | 0.69 | — |
| Linux VM | ready | repeat, 4 workers | 0.807 / 0.814 | 0.16 | 0.30 | 0.69 | — |
| Linux VM | ready | verify | 0.258 / 0.267 | 0.05 | 0.05 | 0.15 | — |

The median four-worker repeat took 0.920 s on the Mac
and 0.814 s in the VM. These are 18% and 16% of a
fresh proof in the median pair. Four workers cut the
wait relative to a single worker for roughly the same
CPU cost. Verifying the saved record took 0.307 s
and 0.267 s.

## Decide whether a batch can pass

[The caller](frame_sizes.ml) gives each validation the same
1,024 inputs. The frame size limit is 1,500. There are
256 batches of each kind.

| Length | Invalid frame | Tests |
| ---: | --- | ---: |
| 0 | Absent | 0 |
| 1,024 | First | 1 |
| 1,024 | Last | 1,024 |
| 1,024 | Absent | 1,024 |

Invalid frames are either of size zero or one above
the maximum. The valid frames include the maximum.
A run makes 524,544 predicate calls. Half of the
batches are accepted.

- `ready` checks `Frames.ready` against the expected
  decision.
- `refuse` negates `Frames.rejected` and checks the
  result against the same expected decision.

The driver constructs the input and expected answers
in advance. A pooled run gives each worker eight batches
at a time. The direct loop and the pool use the same
native program. The proof covers a single decision.
The driver supplies the negation, outer schedule and
comparisons.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | ready | direct | 0.420 / 0.428 | 1.00× | 1.00 | 8.8 | 0.008 | 1.00 |
| Mac | ready | 1 | 0.421 / 0.430 | 0.99× | 1.01 | 8.8 | 0.008 | 1.00 |
| Mac | ready | 2 | 0.241 / 0.252 | 1.71× | 1.13 | 9.3 | 0.017 | 1.05 |
| Mac | ready | 4 | 0.152 / 0.154 | 2.76× | 1.24 | 9.7 | 0.019 | 1.11 |
| Mac | ready | 8 | 0.111 / 0.115 | 3.72× | 1.51 | 10.5 | 0.022 | 1.22 |
| Mac | refuse | direct | 0.545 / 0.556 | 1.00× | 1.00 | 8.8 | 0.008 | 1.00 |
| Mac | refuse | 1 | 0.548 / 0.560 | 0.99× | 1.01 | 8.8 | 0.008 | 1.00 |
| Mac | refuse | 2 | 0.307 / 0.318 | 1.75× | 1.10 | 9.3 | 0.017 | 1.05 |
| Mac | refuse | 4 | 0.181 / 0.184 | 3.02× | 1.17 | 9.7 | 0.019 | 1.11 |
| Mac | refuse | 8 | 0.129 / 0.132 | 4.22× | 1.40 | 10.5 | 0.022 | 1.22 |
| Linux VM | ready | direct | 0.442 / 0.471 | 1.00× | 1.00 | 10.6 | 0.008 | — |
| Linux VM | ready | 1 | 0.458 / 0.479 | 0.95× | 1.05 | 10.6 | 0.008 | — |
| Linux VM | ready | 2 | 0.317 / 0.322 | 1.44× | 1.24 | 10.8 | 0.017 | — |
| Linux VM | ready | 4 | 0.328 / 0.354 | 1.30× | 1.85 | 11.0 | 0.019 | — |
| Linux VM | ready | 8 | 0.567 / 0.611 | 0.76× | 2.88 | 11.4 | 0.022 | — |
| Linux VM | refuse | direct | 0.616 / 0.647 | 1.00× | 1.00 | 10.5 | 0.008 | — |
| Linux VM | refuse | 1 | 0.603 / 0.631 | 1.02× | 0.98 | 10.6 | 0.008 | — |
| Linux VM | refuse | 2 | 0.376 / 0.394 | 1.66× | 1.10 | 10.9 | 0.017 | — |
| Linux VM | refuse | 4 | 0.371 / 0.385 | 1.67× | 1.49 | 11.1 | 0.019 | — |
| Linux VM | refuse | 8 | 0.588 / 0.624 | 1.03× | 2.26 | 11.4 | 0.022 | — |

In the median direct pair, the universal check took
77% of the time of the negated existential check on the
Mac and 72% in the guest. Both paths executed about
340 million instructions per 16 runs on the Mac.
The measurements cover two complete expressions with
different predicates. They cannot tell us what a final
Boolean negation costs in isolation.

The bigger speedup on the Mac belongs to the slower
program. At eight domains the existential version gained
4.22× and took 0.132 ms. The universal version gained
3.72× and finished in 0.115 ms. It spent 1.51 times
the CPU and executed 1.22 times as many instructions
as its direct loop. Peak memory rose from 8.8 to 10.5 MiB.

In the guest, two domains gave the best median for
the universal check and four for the existential one.
At eight domains each version won six pairs against
the other. Neither beat its own two-domain median.
Both hosts allocated 8,200 bytes per direct batch and
22,608 in the eight-domain allocation test.

## Reproduce

Read the individual observations.

- build-ready · [Mac](data/build-ready-mac.json) · [Linux](data/build-ready-linux.json)
- ready · [Mac](data/ready-mac.json) · [Linux](data/ready-linux.json)
- refuse · [Mac](data/refuse-mac.json) · [Linux](data/refuse-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build ready --run ready refuse
```

For fresh measurements, start at the root of the measured
commit, `2ebe0331`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
make vox-package JOBS=4
export OCAMLPATH="$PWD/_build/verified_oxcaml/distribution/aurox/_build/install/default/lib"
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-ready.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-ready-$host.json" --program ready --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/ready-$host.json" --program ready \
  --pair refuse "$out/refuse-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
