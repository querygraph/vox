# How much work should a worker do?

[Samples](../../examples/parallel/samples.ml) contains a call to
`Aurox.Parallel.init` in each of five functions. AnTT checks
the call and the worker together. Six generated statements and
[one law by hand](../../examples/parallel/samples.antt) cover
the application. Another twelve cover the scheduler. What does
it cost to check them? Do fresh workers pay off for a callback
that fits on a few lines?

Run [b2dc659](https://github.com/querygraph/vox/commit/b2dc659)
with OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac has 18
physical Xeon cores. It runs AnTT in an eight-vCPU Colima VM.
The second experiment ran entirely inside that same Linux guest
after the Mac experiment finished. The observations record
the environment and exact inputs, including the version of
the handwritten proofs used for these measurements.

## Time to a checked object

[Mac observations](data/build-samples-mac.json) · [Linux observations](data/build-samples-linux.json)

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
| Mac | prove | 8.611 / 9.571 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | first build | 9.848 / 11.326 | 1.21 | 1.37 | 1.48 | 3.83 |
| Mac | repeated, 1 worker | 1.764 / 2.002 | 0.21 | 0.17 | 0.49 | 1.51 |
| Mac | repeated, 4 workers | 0.980 / 1.126 | 0.12 | 0.20 | 0.70 | 1.52 |
| Mac | verify | 0.295 / 0.316 | 0.04 | 0.03 | 0.26 | 0.24 |
| Linux VM | prove | 8.221 / 9.152 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | first build | 10.352 / 12.041 | 1.26 | 1.34 | 1.06 | — |
| Linux VM | repeated, 1 worker | 1.969 / 2.128 | 0.24 | 0.15 | 1.00 | — |
| Linux VM | repeated, 4 workers | 1.349 / 1.518 | 0.16 | 0.19 | 1.00 | — |
| Linux VM | verify | 0.271 / 0.302 | 0.03 | 0.02 | 0.30 | — |

A store hit with four workers cost 12% of a fresh proof on the
Mac and 16% in the Linux VM. The first build costs extra for the
tool identity and publication. For a single disposable experiment
use `vox prove`. For repeated builds use `vox build`.

## One batch of 262,144 readings

[Mac maxima](data/samples-mac.json) · [Mac exceptions](data/invalid-mac.json) ·
[Linux maxima](data/samples-linux.json) · [Linux exceptions](data/invalid-linux.json)

The [driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trees.py) requests a fresh proof and verifies
the result offline. Then it compiles the caller independently
with `ocamlopt.opt -O3 -bin-annot` using the runtime interfaces
and optimizer metadata. Each of `samples.cmi`, `samples.cmx`
and `samples.o` matched byte for byte. The two experiments on
each host used identical checked runtime objects, statements,
client objects and harness. The native executables include no
proof code.

The [harness](readings.ml) runs the following batches.

- **samples** computes the larger reading at each position with
  `peaks`. The second input is shorter by 17. Every batch checks
  every answer against an independently prepared array.
- **invalid** calls `accept` with a negative reading three
  quarters of the way through and a missing reading at the
  last position. Every batch checks the first exception message.
  The sequential implementation stops on the first error. Other
  positions can run concurrently in a parallel call.

Direct execution uses `Iarray.init` with the same computation.
The checked caller requests eight jobs with grain 64. Limit the
runtime to one, two, four or eight domains. One runs inline.
Each parallel batch includes starting and joining fresh workers.
The [timer](../first/timing.ml) excludes the input setup and
one warm-up batch. Time sixteen batches and profile a separate
batch for allocation. Rotate and reverse the order of the five
variants over twelve rounds.

Times are milliseconds per batch. Speed is the reciprocal of the
median paired time ratio relative to direct execution for the
same workload. The CPU and instruction columns are median paired
ratios to direct execution. Time and CPU cover the timed loop.
Peak memory and retired instructions cover the process.

| System | Batch | Domains | ms min / median | Speed | CPU | Peak MiB | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | samples | direct | 3.843 / 4.095 | 1.00× | 1.00 | 18.29 | 1.00 |
| Mac | samples | 1 | 4.057 / 4.269 | 0.96× | 1.05 | 18.29 | 1.10 |
| Mac | samples | 2 | 14.757 / 15.383 | 0.27× | 5.52 | 67.60 | 5.07 |
| Mac | samples | 4 | 13.019 / 13.962 | 0.30× | 6.39 | 77.25 | 5.20 |
| Mac | samples | 8 | 12.255 / 12.767 | 0.32× | 7.75 | 79.31 | 5.31 |
| Mac | invalid | direct | 2.308 / 2.387 | 1.00× | 1.00 | 10.24 | 1.00 |
| Mac | invalid | 1 | 2.411 / 2.494 | 0.95× | 1.05 | 10.25 | 1.12 |
| Mac | invalid | 2 | 13.797 / 14.342 | 0.17× | 8.78 | 58.87 | 8.14 |
| Mac | invalid | 4 | 11.154 / 11.297 | 0.21× | 9.82 | 67.02 | 7.84 |
| Mac | invalid | 8 | 10.094 / 10.963 | 0.22× | 12.22 | 72.32 | 8.06 |
| Linux VM | samples | direct | 3.930 / 4.143 | 1.00× | 1.00 | 20.39 | — |
| Linux VM | samples | 1 | 3.891 / 4.118 | 1.02× | 0.98 | 20.46 | — |
| Linux VM | samples | 2 | 14.624 / 15.070 | 0.27× | 5.39 | 35.40 | — |
| Linux VM | samples | 4 | 13.679 / 14.457 | 0.29× | 6.68 | 37.05 | — |
| Linux VM | samples | 8 | 16.372 / 17.703 | 0.24× | 8.44 | 38.04 | — |
| Linux VM | invalid | direct | 1.831 / 1.974 | 1.00× | 1.00 | 12.36 | — |
| Linux VM | invalid | 1 | 2.171 / 2.371 | 0.85× | 1.17 | 12.36 | — |
| Linux VM | invalid | 2 | 12.867 / 13.687 | 0.15× | 9.93 | 27.73 | — |
| Linux VM | invalid | 4 | 10.577 / 10.801 | 0.18× | 12.07 | 25.80 | — |
| Linux VM | invalid | 8 | 13.446 / 14.800 | 0.14× | 15.24 | 26.96 | — |

On both hosts, direct execution and one inline worker finish
the maxima within 5% of one another by median paired time.
All the fresh batches took longer. The fastest parallel case
on the Mac, with eight domains, took 12.77 ms against 4.10 ms
direct. In the VM the best parallel median came at four
domains. An early exception increased the gap.

Allocation was almost identical across hosts, successes and
failures. The [allocation profile](https://github.com/querygraph/vox/blob/v0.7.2/vox/bench/native.ml)
counted about 2 MiB per batch direct or inline, and 8 MiB with
two or more domains. Parallel execution includes the scheduler's
result slots as well as starting, sharing work and joining.
These figures measure the combined cost. They do not isolate
the cost of starting domains.

For these tiny callbacks, prefer inline execution. Where an
application can combine many checks per published result, try
[the grouped cursor](BOUNDS.md). Its timings use an existing
pool and a different result type. A proof that workers agree on
a result can't tell us which workload is worth splitting.

## Reproduce

From the checkout, use the [pinned AnTT tools](../../GUIDE.md#configure-antt-once)
and the OxCaml switch. Reserve eight available domains. Each
program builds the scheduler it uses.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-readings.XXXXXXXX")
python3 -B benchmarks/programs/build_cost.py "$out/build.json" \
  --program samples --rounds 10
for program in samples invalid; do
  python3 -B benchmarks/programs/trees.py "$out/$program.json" \
    --program "$program" --rounds 12 --runs 16
done
```
