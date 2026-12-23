# What does a caller pay for an array contract?

[A checked read](../../examples/contracts/counts.mli) requires
a valid index. It promises the selected value. The signature
adds two proof obligations and no branch at the call site.
[Walk through the obligations](../../GUIDE.md#who-has-to-check-the-input).

The installed check caught an in-bounds read of the wrong
cell. With the correct read the checked objects matched
ordinary compilation byte for byte. For this small amount of
work per cell, the direct loop finished sooner in every paired
round against two or more domains on both systems.

## From source to a checked object

Measured [cbf13e95](https://github.com/querygraph/vox/commit/cbf13e9548bde6559b17bb840c4b774cc1e0b4ae)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac and
its Linux guest ran separately. [How to read the tables](PROTOCOL.md)
describes the inputs to each command and the counter limits.
The build ratios use a fresh proof in the same round. Native
speed uses direct execution of the same workload.

Check all seventeen claims in [the module](../../examples/contracts/counts.ml)
and its scheduler. The proof about the worker must show that
the scheduler's choice of index meets the read's precondition.

| System | Source | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | counts | prove | 8.378 / 8.495 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | counts | first build | 9.842 / 9.996 | 1.18 | 1.35 | 1.42 | 3.77 |
| Mac | counts | repeat, 1 worker | 1.787 / 1.801 | 0.21 | 0.18 | 0.48 | 1.50 |
| Mac | counts | repeat, 4 workers | 0.980 / 0.993 | 0.12 | 0.20 | 0.57 | 1.51 |
| Mac | counts | verify | 0.302 / 0.310 | 0.04 | 0.03 | 0.26 | 0.24 |
| Linux VM | counts | prove | 8.467 / 8.560 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | counts | first build | 10.775 / 10.873 | 1.27 | 1.34 | 1.07 | — |
| Linux VM | counts | repeat, 1 worker | 2.033 / 2.062 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | counts | repeat, 4 workers | 1.385 / 1.417 | 0.16 | 0.19 | 1.00 | — |
| Linux VM | counts | verify | 0.291 / 0.296 | 0.03 | 0.02 | 0.29 | — |

Rebuilding without an edit used 12% of the fresh proof time
on the Mac and 16% in Linux with four workers. Verification
of a saved directory ran in under a third of a second at
the median on both systems. This last command checks local
consistency. It does not repeat the kernel proof.

The Mac instruction count for a repeated build is higher
than for a fresh proof. The Mac process is doing local checks
while the fresh proof sends work to the guest. Mac counters
exclude the work done by Docker services.

## Read and publish an answer

[The client](counters.ml) includes both signed limits in
every 256 elements. Prepare the inputs before timing.

- `counts` publishes the signed value and compares every
  output to its source.
- `selected` compares the checked read to an ordinary array
  read in the worker. The caller checks every Boolean.
  The native optimizer may eliminate a redundant read.

These are two different computations. Neither runs a contract
monitor. The byte comparison tests whether the proof process
changed the program which the author supplied.

Each batch works on 262,144 inputs. The direct loop uses
`Iarray.init` and the same ordinary worker operation.
The parallel calls in the checked module request eight domains
and a grain of 256. The harness varies the available capacity
from one to eight, including worker startup and teardown in
every batch. Vox verifies the workers and their relationship
to the scheduler. The benchmarking client and the runtime
assumptions in the [Guide](../../GUIDE.md#put-the-parallel-call-in-your-module)
remain outside that proof.

The harness alternates the two workloads at each domain
count, using one executable for both. Each speedup uses
the direct run of that same workload as its baseline.

| System | Workload | Domains | ms min / median | Speed | CPU | Peak MiB | Allocated MiB | Instructions |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | counts | direct | 2.443 / 2.524 | 1.00× | 1.00 | 10.2 | 2.000 | 1.00 |
| Mac | counts | 1 | 2.496 / 2.654 | 0.95× | 1.05 | 10.2 | 2.000 | 1.12 |
| Mac | counts | 2 | 11.864 / 12.051 | 0.21× | 6.90 | 50.4 | 8.001 | 6.35 |
| Mac | counts | 4 | 9.417 / 9.697 | 0.26× | 7.75 | 61.5 | 8.002 | 6.10 |
| Mac | counts | 8 | 8.932 / 9.121 | 0.28× | 9.36 | 66.0 | 8.004 | 6.26 |
| Mac | selected | direct | 2.109 / 2.200 | 1.00× | 1.00 | 10.2 | 2.000 | 1.00 |
| Mac | selected | 1 | 2.263 / 2.307 | 0.95× | 1.05 | 10.2 | 2.000 | 1.13 |
| Mac | selected | 2 | 11.806 / 12.010 | 0.18× | 7.98 | 54.4 | 8.001 | 6.92 |
| Mac | selected | 4 | 9.129 / 9.317 | 0.23× | 8.76 | 59.5 | 8.002 | 6.61 |
| Mac | selected | 8 | 8.765 / 8.894 | 0.25× | 10.64 | 67.6 | 8.004 | 6.77 |
| Linux VM | counts | direct | 2.138 / 2.221 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | counts | 1 | 2.662 / 2.716 | 0.81× | 1.23 | 12.4 | 2.000 | — |
| Linux VM | counts | 2 | 11.816 / 12.945 | 0.17× | 8.19 | 27.7 | 8.001 | — |
| Linux VM | counts | 4 | 10.017 / 10.535 | 0.21× | 9.50 | 25.9 | 8.002 | — |
| Linux VM | counts | 8 | 12.948 / 13.498 | 0.17× | 12.10 | 27.5 | 8.004 | — |
| Linux VM | selected | direct | 2.291 / 2.362 | 1.00× | 1.00 | 12.4 | 2.000 | — |
| Linux VM | selected | 1 | 2.588 / 2.678 | 0.89× | 1.13 | 12.4 | 2.000 | — |
| Linux VM | selected | 2 | 12.161 / 12.828 | 0.18× | 7.69 | 27.2 | 8.001 | — |
| Linux VM | selected | 4 | 10.009 / 10.381 | 0.23× | 8.75 | 26.1 | 8.002 | — |
| Linux VM | selected | 8 | 12.586 / 13.854 | 0.17× | 11.31 | 27.3 | 8.004 | — |

Moving the comparison into the worker left the allocation
profile essentially unchanged. The direct loop allocated
2 MiB per batch. The parallel path allocated about 8 MiB
once it needed multiple domains. Its temporary result slots
can hold either a value or an exception before the final
ordered array is built.

At eight domains the Mac spent 9.121 ms per batch returning
readings, compared with 2.524 ms directly. Linux spent 13.498
and 2.221 ms. The Linux four-domain runs were more variable,
but even their minima exceeded the direct medians by a wide
margin. A scheduler that starts fresh workers and preserves
failure order needs more work per position to pay for itself
on these inputs.

## Reproduce

Read the individual observations.

- build-counts · [Mac](data/build-counts-mac.json) · [Linux](data/build-counts-linux.json)
- counts · [Mac](data/counts-mac.json) · [Linux](data/counts-linux.json)
- selected · [Mac](data/selected-mac.json) · [Linux](data/selected-linux.json)

To regenerate both tables from those files, use a checkout
containing this report. Run from the repository root.

```sh
export PYTHONPATH="$PWD/vox"
python3 -B benchmarks/programs/report.py \
  --build counts --run counts selected
```

For fresh measurements, start at the root of the measured
commit, `cbf13e95`, on each host.
[Configure AnTT](../../GUIDE.md#configure-antt-once) first.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-counts.XXXXXXXX")
case $(uname -s) in
  Darwin) host=mac ;;
  Linux) host=linux ;;
esac
python3 -B benchmarks/programs/build_cost.py \
  "$out/build-counts-$host.json" --program counts --rounds 10
python3 -B benchmarks/programs/trees.py \
  "$out/counts-$host.json" --program counts \
  --pair selected "$out/selected-$host.json" --rounds 12 --runs 16
printf '%s\n' "$out"
```

To summarize those new files, use the reporting checkout and
add `--host "$host" --data "$out"` to the table command with
the host name and output directory from the experiment.
