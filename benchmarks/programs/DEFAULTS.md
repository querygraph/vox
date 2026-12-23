# When does the default run?

[The configuration module](../../examples/defaults/) offers
two ways to fill in missing values. [The Guide](../../GUIDE.md#can-a-default-fail-when-the-value-is-present)
shows why the difference matters when producing a fallback
can fail.

Use a match when the fallback should only run on `None`.
With a default already in hand, both paths allocate the
same number of bytes. The larger cost here is how we
collect the answers from multiple domains.

## From source to a checked object

Measured [a16d03b7](https://github.com/querygraph/vox/commit/a16d03b72401c851a3f878d51377a3f7544cf1e4)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Eight claims cover the predicates, the precondition on
`extract`, a common result rule for `read` and `choose` and
the rule at each index for `fill` and `select`. Scheduling
contributes 24 claims. Neither implementation needs an
authored proof.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | defaults | prove | 7.496 / 7.675 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | defaults | first build | 8.826 / 8.898 | 1.16 | 1.29 | 1.28 | 3.57 |
| Mac | defaults | repeat, 1 worker | 1.586 / 1.610 | 0.21 | 0.17 | 0.70 | 1.45 |
| Mac | defaults | repeat, 4 workers | 0.880 / 0.884 | 0.12 | 0.18 | 0.72 | 1.45 |
| Mac | defaults | verify | 0.317 / 0.321 | 0.04 | 0.04 | 0.42 | 0.27 |
| Linux VM | defaults | prove | 7.427 / 7.479 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | defaults | first build | 8.637 / 8.685 | 1.16 | 1.24 | 1.01 | — |
| Linux VM | defaults | repeat, 1 worker | 1.599 / 1.622 | 0.22 | 0.13 | 1.00 | — |
| Linux VM | defaults | repeat, 4 workers | 0.854 / 0.862 | 0.12 | 0.14 | 1.00 | — |
| Linux VM | defaults | verify | 0.277 / 0.280 | 0.04 | 0.02 | 0.24 | — |

With four workers, rebuilding takes under 0.9 seconds at
the median on both systems. Checking an existing receipt
takes about a third of a second. These are different
operations. A change to the fallback or its contract
requires a new check.

## A default that is already available

[The driver](defaults.ml) gives both workers the same array
of 262,144 optional integers and the same fallback, −13.
Every fourth entry is absent except where the test first
inserts `Some min_int` or `Some max_int`.

- `defaults` uses `Option.value` in the direct and pooled calls.
- `branches` matches on `Some` and `None`.

Both pools accept up to eight jobs with a grain of 256.
A direct loop calls `Iarray.init` with the corresponding
operation. Each timed batch includes a comparison of every
output with a reference computed in advance. Both functions
read an integer supplied before timing. Computing the
fallback inside a worker would be a different experiment.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | defaults | direct | 3.028 / 3.079 | 1.00× | 1.00 | 22.2 | 2.000 | 1.00 |
| Mac | defaults | 1 | 2.961 / 3.091 | 1.01× | 0.99 | 22.3 | 2.001 | 0.98 |
| Mac | defaults | 2 | 11.280 / 11.937 | 0.26× | 5.39 | 62.6 | 8.002 | 3.65 |
| Mac | defaults | 4 | 8.129 / 8.405 | 0.37× | 5.26 | 73.5 | 8.003 | 3.48 |
| Mac | defaults | 8 | 7.738 / 7.854 | 0.39× | 6.52 | 82.0 | 8.006 | 3.72 |
| Mac | branches | direct | 2.962 / 3.045 | 1.00× | 1.00 | 22.2 | 2.000 | 1.00 |
| Mac | branches | 1 | 2.940 / 3.007 | 0.99× | 1.01 | 22.2 | 2.001 | 1.00 |
| Mac | branches | 2 | 11.478 / 11.726 | 0.26× | 5.45 | 61.6 | 8.002 | 3.72 |
| Mac | branches | 4 | 8.300 / 8.489 | 0.36× | 5.41 | 79.6 | 8.003 | 3.55 |
| Mac | branches | 8 | 7.605 / 7.900 | 0.39× | 6.62 | 82.0 | 8.006 | 3.79 |
| Linux VM | defaults | direct | 3.219 / 3.274 | 1.00× | 1.00 | 24.3 | 2.000 | — |
| Linux VM | defaults | 1 | 3.188 / 3.274 | 1.01× | 0.99 | 24.3 | 2.001 | — |
| Linux VM | defaults | 2 | 11.136 / 11.386 | 0.29× | 4.81 | 47.0 | 8.002 | — |
| Linux VM | defaults | 4 | 8.909 / 8.955 | 0.36× | 5.21 | 49.5 | 8.003 | — |
| Linux VM | defaults | 8 | 10.119 / 10.576 | 0.31× | 7.72 | 52.1 | 8.006 | — |
| Linux VM | branches | direct | 3.149 / 3.219 | 1.00× | 1.00 | 24.3 | 2.000 | — |
| Linux VM | branches | 1 | 3.271 / 3.289 | 0.98× | 1.02 | 24.3 | 2.001 | — |
| Linux VM | branches | 2 | 11.011 / 11.399 | 0.28× | 4.97 | 47.2 | 8.002 | — |
| Linux VM | branches | 4 | 8.873 / 9.020 | 0.36× | 5.38 | 49.5 | 8.003 | — |
| Linux VM | branches | 8 | 10.149 / 10.562 | 0.31× | 7.85 | 53.0 | 8.006 | — |

The direct call to `Option.value` takes 1.029 times the
time of a match on the Mac and 1.020 times in the Linux VM
at the median of the paired ratios. With eight jobs the
ratios are 0.997 and 1.001. There is little reason to choose
a spelling on speed grounds.

With either spelling, eight jobs allocate 8,395,000 bytes
against 2,097,240 for a direct call. They use over six
times the CPU on the Mac and over seven times in the VM.
No run with two or more jobs beats its direct counterpart.
For such a small operation per entry, keep the direct
loop. The difference in allocation gives us a specific
place to look for a cheaper way to return results.

## Reproduce

Read the individual observations.

- build-defaults · [Mac](data/build-defaults-mac.json) · [Linux](data/build-defaults-linux.json)
- defaults · [Mac](data/defaults-mac.json) · [Linux](data/defaults-linux.json)
- branches · [Mac](data/branches-mac.json) · [Linux](data/branches-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build defaults --run defaults branches
```

For fresh measurements, start at the root of the measured
commit, `a16d03b7`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-defaults.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-defaults-$host.json" --program defaults --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/defaults-$host.json" --program defaults \
  --pair branches "$out/branches-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
