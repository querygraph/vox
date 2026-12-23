# What is the cost of checked signed arithmetic?

[Adjust](../../examples/arithmetic/adjust.ml) adds a signed
correction to each reading. Stop at either signed limit. For
a change that must be reversible, opt into modular arithmetic
at two operations. The [interface](../../examples/arithmetic/adjust.mli)
asks for a proof of reversibility and for a property at every
position in a batch. The run checks seven claims for the
application and twelve scheduler claims with both AnTT kernels.

Use [b5668af](https://github.com/querygraph/vox/commit/b5668af885c5b7eb258014ca0cb72751138b88b0),
OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac has 18 physical
Xeon cores and runs AnTT in an eight-vCPU Colima guest. We then
ran the whole experiment inside that same Linux guest. The two
runs were separate.

## From an edit to a usable object

[Mac observations](data/build-adjust-mac.json) · [Linux observations](data/build-adjust-linux.json)

Run the [build driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/build_cost.py) for ten rounds. Rotate and
reverse the order of five fresh command invocations. Require
identical proofs, statements, worker and runtime contracts,
tools and linkable native objects within each experiment.

- `prove` compiles and replays both kernels in a new directory.
- A first `build` also fingerprints the tools and publishes to an
  empty local store.
- A repeated `build` examines the existing result and its inputs
  with one or four workers reading tool files. A hit skips replay.
- `verify` compares a saved proof with the source and driver.
  It assumes a trusted record and does not check the current
  compiler.

Times are in seconds. Each ratio divides the observed cost by
the cost of `prove` in the same round and takes the median.
CPU, peak resident memory and retired instructions cover local
processes. The Mac wall time includes the Docker service, which
is outside its process counters. A dash marks a missing counter.

| System | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | prove | 8.675 / 8.859 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | first build | 10.292 / 10.431 | 1.18 | 1.36 | 1.42 | 3.80 |
| Mac | repeated, 1 worker | 1.811 / 1.847 | 0.21 | 0.18 | 0.46 | 1.51 |
| Mac | repeated, 4 workers | 1.029 / 1.038 | 0.12 | 0.20 | 0.61 | 1.52 |
| Mac | verify | 0.320 / 0.333 | 0.04 | 0.04 | 0.26 | 0.24 |
| Linux VM | prove | 8.340 / 8.571 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | first build | 10.694 / 10.763 | 1.26 | 1.33 | 1.07 | — |
| Linux VM | repeated, 1 worker | 2.056 / 2.094 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | repeated, 4 workers | 1.427 / 1.453 | 0.17 | 0.19 | 1.00 | — |
| Linux VM | verify | 0.302 / 0.315 | 0.04 | 0.02 | 0.30 | — |

With four workers, an intact local result cost 12% of the
time of a fresh proof on the Mac and 17% in the VM. Comparing
only wall times would miss the additional work for fingerprinting
tools. The first build retired 3.80 times as many instructions
in local Mac processes as `prove`. AnTT ran outside that count.
Use the local store when you expect to build again.

## Adding a correction at 262,144 positions

[Mac adjustments](data/adjust-mac.json) · [Mac monotonicity](data/monotone-mac.json) ·
[Linux adjustments](data/adjust-linux.json) · [Linux monotonicity](data/monotone-linux.json)

The [driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trees.py) obtains a new proof, runs offline
verification and independently compiles the caller with
`ocamlopt.opt -O3 -bin-annot`. It supplies the interface and
optimizer metadata for the runtime. It compares the `.cmi`,
`.cmx` and `.o` files for `adjust` byte for byte. They matched
on each system, as did the proof statements and runtime objects
for the two workloads on that system.

The [native client](adjustments.ml) puts one quarter of the
inputs near each signed limit and the rest near zero. It
runs two batches.

- **adjust** applies corrections between −1,001 and 1,001.
  The last 17 positions have no correction. We check each
  result against a reference computed ahead of time using
  wider integer arithmetic.
- **monotone** applies the same positive correction of 500
  throughout and tests that every result is at least as high
  as the original. The client checks the length and each bit.

Use `Iarray.init` for the direct measurement with the same
`Adjust.add` implementation. The checked parallel calls ask
for eight jobs and a grain of 1,024. Test capacities of one,
two, four and eight. One runs inline. Each parallel batch
starts and joins fresh workers. The [harness](runner.ml)
excludes input generation, one warm-up batch and the subsequent
collection. It times sixteen batches, including the result checks.
Use a separate process for allocation. Rotate and reverse the
order of the five configurations over twelve rounds.

Times are milliseconds per batch. Speed is the reciprocal of the
median paired time ratio relative to direct execution for the
same workload. The CPU and instruction columns are median paired
ratios to direct execution. Time and CPU cover the timed loop.
Peak memory and retired instructions cover the process.

| System | Batch | Domains | ms min / median | Speed | CPU | Peak MiB | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | adjust | direct | 3.134 / 3.258 | 1.00× | 1.00 | 18.26 | 1.00 |
| Mac | adjust | 1 | 3.308 / 3.448 | 0.94× | 1.07 | 18.26 | 1.09 |
| Mac | adjust | 2 | 12.751 / 13.000 | 0.25× | 5.82 | 63.95 | 5.01 |
| Mac | adjust | 4 | 11.237 / 11.644 | 0.28× | 6.72 | 66.72 | 5.14 |
| Mac | adjust | 8 | 10.766 / 11.022 | 0.30× | 8.31 | 75.17 | 5.31 |
| Mac | monotone | direct | 2.965 / 3.289 | 1.00× | 1.00 | 10.21 | 1.00 |
| Mac | monotone | 1 | 3.158 / 3.305 | 0.98× | 1.02 | 10.22 | 1.09 |
| Mac | monotone | 2 | 12.383 / 13.216 | 0.25× | 5.83 | 54.24 | 5.87 |
| Mac | monotone | 4 | 9.884 / 10.472 | 0.32× | 6.43 | 66.37 | 5.64 |
| Mac | monotone | 8 | 9.579 / 9.998 | 0.33× | 7.86 | 67.21 | 5.77 |
| Linux VM | adjust | direct | 3.304 / 3.458 | 1.00× | 1.00 | 20.52 | — |
| Linux VM | adjust | 1 | 3.429 / 3.585 | 0.97× | 1.03 | 20.52 | — |
| Linux VM | adjust | 2 | 12.698 / 13.109 | 0.26× | 5.37 | 35.39 | — |
| Linux VM | adjust | 4 | 11.754 / 12.419 | 0.28× | 6.59 | 37.53 | — |
| Linux VM | adjust | 8 | 14.219 / 15.380 | 0.23× | 8.21 | 37.65 | — |
| Linux VM | monotone | direct | 2.771 / 2.849 | 1.00× | 1.00 | 12.36 | — |
| Linux VM | monotone | 1 | 2.854 / 2.988 | 0.97× | 1.03 | 12.36 | — |
| Linux VM | monotone | 2 | 11.733 / 12.563 | 0.23× | 6.30 | 28.79 | — |
| Linux VM | monotone | 4 | 9.485 / 10.039 | 0.29× | 7.10 | 25.89 | — |
| Linux VM | monotone | 8 | 12.444 / 13.553 | 0.21× | 9.31 | 27.38 | — |

The fastest fresh parallel median for the adjustment was
11.022 ms with eight domains on the Mac and 12.419 ms with
four in the VM. Direct execution took 3.258 ms and 3.458 ms
respectively. A single inline worker came within 7% of direct
execution by median paired time on both workloads and hosts.

The [allocation profile](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml) counted
2,097,160 bytes direct and 2,097,200 bytes inline in both
experiments. Parallel execution allocated about 8 MiB per batch.
The checked initializer has a scheduler and intermediate slots
in addition to the final results. The measurements cover these
costs together with fresh worker starts and joins. Reusing a
pool or combining many readings into one publication would be a
different experiment.

Prefer one domain for these two callbacks at this size. The
result does not predict what a batch of more expensive operations
will do. For one example of changing the work per published
value see [the grouped cursor](BOUNDS.md).

## Reproduce

From the checkout, use the [pinned AnTT tools](../../GUIDE.md#configure-antt-once)
and the OxCaml switch. Reserve eight available domains. Each
program builds the scheduler it uses.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-adjust.XXXXXXXX")
python3 -B benchmarks/programs/build_cost.py "$out/build.json" \
  --program adjust --rounds 10
for program in adjust monotone; do
  python3 -B benchmarks/programs/trees.py "$out/$program.json" \
    --program "$program" --rounds 12 --runs 16
done
```
