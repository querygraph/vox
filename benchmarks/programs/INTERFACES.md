# Two modules, three theorems, one native program

The [circuit](../../examples/circuit/) uses an operation in
[another compilation unit](../../examples/circuit/polarity.mli).
The library must show the operation cancels itself. The client
proves its result for any such operation. Vox generates the
application of that theorem to the actual library. AnTT checks
all three statements. Changing the adapter preserves the proof
but changes the native code.

These measurements use [97bd780](https://github.com/querygraph/vox/commit/97bd780)
and the drivers alongside this report. The Mac has 18 physical
Xeon cores. Its AnTT checks run in the existing Linux container.
The second set runs entirely within the eight-vCPU Linux VM on
that same Mac. Both use OxCaml 5.4.0+ox and the same Rattle
revision `3237c149`. Test the two environments separately. Neither
is a measure of Linux on dedicated hardware.

## How long does an edit take?

[Mac trials](data/build-mac.json) · [Linux trials](data/build-linux.json)

The [build driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/build_cost.py) rotates the order and reverses
each successive pair over ten rounds. It uses the inverting
adapter throughout. It compares all six native objects and
interfaces, generated modules, statements, source and tool
identities. Each row measures a new invocation of the CLI.

- `prove` builds the native project and replays both kernels in
  a new proof directory. A fresh `build` does that plus identifying
  the tools and publishing a reusable result in an empty store.
- A repeated `build` looks up the previous result, checks the
  current inputs and validates the evidence. One or four workers
  read the tool files. There is no new kernel replay on a hit.
- `verify` checks the saved proof directory in isolation against
  current source and driver inputs. It does not check the current
  compiler installation and cannot replace a fresh proof on a
  machine that cannot trust the supplied evidence.

Wall times are minimum and median seconds. The last columns give
median within-round ratios relative to `prove`. Lower costs
correspond to smaller ratios.

| System | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | prove | 7.691 / 8.008 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | first build | 9.138 / 9.438 | 1.18 | 1.43 | 1.39 | 3.36 |
| Mac | repeated, 1 worker | 1.716 / 1.777 | 0.22 | 0.21 | 0.48 | 1.25 |
| Mac | repeated, 4 workers | 0.930 / 0.963 | 0.12 | 0.24 | 0.60 | 1.26 |
| Mac | verify | 0.234 / 0.240 | 0.03 | 0.03 | 0.22 | 0.14 |
| Linux VM | prove | 7.688 / 7.861 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | first build | 9.772 / 9.840 | 1.26 | 1.37 | 1.06 | — |
| Linux VM | repeated, 1 worker | 1.956 / 1.996 | 0.25 | 0.17 | 1.00 | — |
| Linux VM | repeated, 4 workers | 1.209 / 1.252 | 0.16 | 0.20 | 1.00 | — |
| Linux VM | verify | 0.208 / 0.218 | 0.03 | 0.02 | 0.25 | — |

Four workers took 54% of the wall time of one worker on the Mac
and 62% in the VM for a repeated build. The paired CPU ratios
were 1.13 and 1.17. On both machines the first `build` cost
more than `prove`. Choose `prove` for fresh evidence or `build`
for an edit loop. There's no partial reuse yet after a change
to a provider.

CPU, peak resident memory and retired instructions here measure
host processes as reported by the local tools. Docker service
work does not appear in the Mac CLI counters, though its elapsed
time is included. A dash indicates that the host provided no
instruction count. The ratios between command paths on one
machine cannot establish a cross-platform efficiency ranking.

## What does the application cost?

[Mac inverting](data/inverting-mac.json) · [Mac straight](data/straight-mac.json) ·
[Linux inverting](data/inverting-linux.json) · [Linux straight](data/straight-linux.json)

The [native driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trees.py) builds a fresh proof and checks its
result offline. It compiles each library and client independently
with `ocamlopt.opt -O3 -bin-annot` and requires identical `.cmi`,
`.cmx` and `.o` files. Only the checked pair goes into the measured
executable. No prover runs inside it.

Each [batch](routes.ml) uses all 16,384 routes of length fourteen,
at both initial levels. Compare the observed return value to the
initial bit and check the compiled property. The first value is
independent of how the property computes its answer. The direct
baseline uses `Iarray.init`. The other rows use
`Aurox.Parallel.init` with grain 64. One domain runs inline.
Two, four and eight share a pool for the duration of each process.

Use twelve rounds in rotating and reversing order. The [timer](runner.ml)
excludes input construction, creation of the pool and one warm-up
batch. Run sixteen batches per observation. Check every output.
Separately profile allocations for one batch, including pool setup.
Peak RSS and instructions cover the entire process. Time and CPU
cover the measured batches. Report milliseconds per batch, each
as minimum and median. Speed is the reciprocal of the median paired
time ratio to direct serial execution. CPU and instructions are
paired ratios in the opposite direction, parallel divided by serial.

| System | Adapter | Domains | ms min / median | Speed | CPU | Peak MiB | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | inverting | direct | 3.957 / 4.098 | 1.00× | 1.00 | 17.04 | 1.00 |
| Mac | inverting | 1 | 3.889 / 4.048 | 1.01× | 0.99 | 17.04 | 1.01 |
| Mac | inverting | 2 | 3.045 / 3.265 | 1.26× | 1.43 | 30.87 | 1.62 |
| Mac | inverting | 4 | 2.013 / 2.095 | 1.95× | 1.56 | 32.89 | 1.80 |
| Mac | inverting | 8 | 1.613 / 1.667 | 2.47× | 1.81 | 33.20 | 2.24 |
| Mac | straight | direct | 3.838 / 4.014 | 1.00× | 1.00 | 17.04 | 1.00 |
| Mac | straight | 1 | 3.835 / 4.054 | 0.99× | 1.01 | 17.04 | 1.01 |
| Mac | straight | 2 | 3.110 / 3.227 | 1.24× | 1.45 | 29.09 | 1.74 |
| Mac | straight | 4 | 2.057 / 2.207 | 1.81× | 1.62 | 32.71 | 1.92 |
| Mac | straight | 8 | 1.631 / 1.676 | 2.39× | 1.88 | 33.81 | 2.42 |
| Linux VM | inverting | direct | 4.347 / 4.442 | 1.00× | 1.00 | 19.11 | — |
| Linux VM | inverting | 1 | 4.345 / 4.481 | 0.99× | 1.01 | 19.11 | — |
| Linux VM | inverting | 2 | 3.312 / 3.518 | 1.27× | 1.39 | 31.04 | — |
| Linux VM | inverting | 4 | 2.602 / 2.928 | 1.51× | 1.63 | 31.77 | — |
| Linux VM | inverting | 8 | 2.886 / 3.149 | 1.43× | 1.76 | 36.28 | — |
| Linux VM | straight | direct | 4.086 / 4.251 | 1.00× | 1.00 | 19.11 | — |
| Linux VM | straight | 1 | 4.172 / 4.254 | 0.99× | 1.01 | 19.11 | — |
| Linux VM | straight | 2 | 3.216 / 3.435 | 1.24× | 1.41 | 31.69 | — |
| Linux VM | straight | 4 | 2.405 / 2.604 | 1.61× | 1.61 | 34.40 | — |
| Linux VM | straight | 8 | 2.854 / 3.055 | 1.38× | 1.81 | 36.44 | — |

On this workload the lowest median used eight domains on the Mac
and four in the VM. Extra workers also cost CPU and memory. A
direct batch allocated 262,152 bytes. The eight-domain allocation
profile recorded 1,054,696 bytes, including pool setup. There is
no claim of an optimal grain or a general speedup.

## Reproduce

Start from the repository root with the compiler, installed Aurox
0.3.0 runtime and [pinned AnTT tools](../../GUIDE.md#configure-antt-once).
Set the same environment for the entire experiment and choose a
machine with at least eight available domains.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-cost.XXXXXXXX")
python3 -B benchmarks/programs/build_cost.py "$out/build.json" --rounds 10
for program in inverting straight; do
  python3 -B benchmarks/programs/trees.py "$out/$program.json" \
    --program "$program" --rounds 12 --runs 16
done
```
