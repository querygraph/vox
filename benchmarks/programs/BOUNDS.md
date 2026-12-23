# How much work per result?

A [cursor](../../examples/bounds/cursor.ml) takes a signed step,
can deliberately wrap and can read an immutable neighbor. Its
[signature](../../examples/bounds/cursor.mli) asks for Boolean
properties and the [author](../../examples/bounds/cursor.antt)
states how far the cursor may move. Vox supplies seven proof
terms, the author supplies one. Both AnTT kernels check all
eight, without axioms. Once the program is built, can it use
more cores effectively?

These measurements use [41c47e4](https://github.com/querygraph/vox/commit/41c47e4),
OxCaml 5.4.0+ox and Rattle `3237c149`. The Mac has 18 physical
Xeon cores. Its AnTT tools run in the Colima VM. For the second
run the compiler, command and native application also run in
that eight-vCPU Linux guest on the same Mac. The two experiments
ran separately. The full observations and environment are in the
linked files.

## Time from editing to a checked object

[Mac observations](data/build-cursor-mac.json) · [Linux observations](data/build-cursor-linux.json)

Run the [driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/build_cost.py) for ten rounds. Rotate and
reverse the order of five fresh command invocations. Verify the
same source, translated definitions, proofs, statements, tools
and linkable native objects on every round.

- `prove` compiles and replays both kernels in a fresh directory.
- The first `build` also identifies the tools and publishes a
  reusable result into an empty store.
- A repeat `build` examines the existing proof and checks its
  inputs, with one or four workers reading tool files. A hit
  skips the kernel replay.
- `verify` checks a saved proof directory against current source
  and driver inputs. It assumes a trusted record and does not
  attest the current compiler.

Times are in seconds. Each ratio divides the observed cost by
the cost of `prove` in the same round and takes the median.
CPU, peak resident memory and instructions refer to local
processes. The Mac wall time includes the Docker service, which
is outside its process counters. A dash means a counter was
unavailable.

| System | Command | s min / median | Wall | CPU | Peak RSS | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Mac | prove | 5.950 / 6.048 | 1.00 | 1.00 | 1.00 | 1.00 |
| Mac | first build | 7.359 / 7.675 | 1.26 | 1.46 | 1.43 | 3.95 |
| Mac | repeated, 1 worker | 1.768 / 1.841 | 0.30 | 0.24 | 0.46 | 1.58 |
| Mac | repeated, 4 workers | 0.970 / 1.012 | 0.17 | 0.27 | 0.64 | 1.60 |
| Mac | verify | 0.258 / 0.269 | 0.04 | 0.04 | 0.23 | 0.20 |
| Linux VM | prove | 5.663 / 6.579 | 1.00 | 1.00 | 1.00 | — |
| Linux VM | first build | 8.403 / 9.076 | 1.38 | 1.51 | 1.06 | — |
| Linux VM | repeated, 1 worker | 1.982 / 2.325 | 0.35 | 0.22 | 1.00 | — |
| Linux VM | repeated, 4 workers | 1.358 / 1.522 | 0.23 | 0.28 | 1.00 | — |
| Linux VM | verify | 0.230 / 0.269 | 0.04 | 0.03 | 0.26 | — |

A repeat build with four workers took 55% of a one-worker
repeat on the Mac and 66% on Linux by paired wall time.
The corresponding CPU ratios were 1.14 and 1.25. Choose
`build` for repeated checks of unchanged inputs. A change to
the cursor still requires a fresh replay.

## One Boolean or 256 checks?

[Mac per position](data/cursor-mac.json) · [Mac grouped](data/grouped-mac.json) ·
[Linux per position](data/cursor-linux.json) · [Linux grouped](data/grouped-linux.json)

The [execution driver](https://github.com/querygraph/vox/blob/v0.7.2/benchmarks/programs/trees.py) requests a new proof, verifies
the result offline and compiles the same module independently
with `ocamlopt.opt -O3 -bin-annot`. Every checked `.cmi`, `.cmx`
and `.o` matches its direct build byte for byte. The executable
links the checked cursor with Aurox 0.3.0. No prover runs
inside it. The cursor has the eight theorems. The
[benchmark client](positions.ml) has an independent calculation
using wider arithmetic and tests each observed answer.

Every batch visits 262,144 positions, covering 128 array lengths
including zero, and 256 signed inputs including both limits.
The client needs a single answer to “did all the checks pass?”
The **cursor** rows publish one Boolean per position. The
**grouped** rows combine 256 adjacent positions before
publishing one Boolean. Both test all positions on success.
This changes what the caller can observe. A client needing
individual results cannot directly substitute one for the other.

The direct baseline uses `Iarray.init`. One domain uses
`Aurox.Parallel.init` inline. Several domains share a worker
pool. Each claim covers 1,024 positions, with grain 1,024 for
the first layout and four for the second. Run twelve rounds in
rotating and reversed order. The [timer](runner.ml) excludes
input setup, pool construction and a warm-up batch. Time
sixteen batches and check all the output. Profile one further
batch with pool setup for allocations.

Times are milliseconds per batch. Within each layout speed is
the reciprocal of the median paired time ratio relative to
direct execution. CPU and instruction columns give the median
paired ratios to direct execution. Time and CPU cover the timed
loop. Peak memory and retired instructions cover the process.

| System | Layout | Domains | ms min / median | Speed | CPU | Peak MiB | Instructions |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Mac | cursor | direct | 5.950 / 6.064 | 1.00× | 1.00 | 8.98 | 1.00 |
| Mac | cursor | 1 | 5.975 / 6.049 | 1.00× | 1.00 | 8.98 | 0.99 |
| Mac | cursor | 2 | 13.628 / 14.870 | 0.42× | 3.60 | 54.27 | 3.85 |
| Mac | cursor | 4 | 9.645 / 10.249 | 0.60× | 3.54 | 76.75 | 3.54 |
| Mac | cursor | 8 | 8.553 / 9.423 | 0.65× | 4.22 | 74.51 | 3.68 |
| Mac | grouped | direct | 2.509 / 2.572 | 1.00× | 1.00 | 3.09 | 1.00 |
| Mac | grouped | 1 | 2.524 / 2.577 | 1.00× | 1.00 | 3.10 | 1.00 |
| Mac | grouped | 2 | 1.376 / 1.386 | 1.86× | 1.07 | 4.03 | 1.02 |
| Mac | grouped | 4 | 0.716 / 0.722 | 3.57× | 1.08 | 4.71 | 1.03 |
| Mac | grouped | 8 | 0.425 / 0.445 | 5.78× | 1.22 | 5.51 | 1.05 |
| Linux VM | cursor | direct | 5.451 / 5.598 | 1.00× | 1.00 | 11.15 | — |
| Linux VM | cursor | 1 | 5.360 / 5.588 | 1.00× | 1.00 | 11.15 | — |
| Linux VM | cursor | 2 | 13.450 / 13.924 | 0.40× | 3.76 | 35.07 | — |
| Linux VM | cursor | 4 | 9.744 / 10.375 | 0.54× | 3.94 | 43.22 | — |
| Linux VM | cursor | 8 | 14.191 / 14.936 | 0.38× | 6.38 | 56.38 | — |
| Linux VM | grouped | direct | 2.807 / 2.864 | 1.00× | 1.00 | 5.25 | — |
| Linux VM | grouped | 1 | 2.829 / 2.928 | 0.99× | 1.01 | 5.38 | — |
| Linux VM | grouped | 2 | 1.596 / 1.635 | 1.75× | 1.08 | 5.88 | — |
| Linux VM | grouped | 4 | 0.978 / 1.018 | 2.80× | 1.18 | 6.25 | — |
| Linux VM | grouped | 8 | 0.942 / 1.109 | 2.60× | 1.28 | 6.94 | — |

The individual answers were costly. A direct batch allocated
2,097,160 bytes on either host. An eight-domain profile including
the pool allocated 8,394,728 bytes. Adding workers lost on
elapsed time as well as CPU. Grouping reduced those allocations
to 8,200 and 38,888 bytes. The grouped direct loop was already
faster before adding workers.

For groups the lowest median on the Mac came from eight domains,
with a paired speedup of 5.78× over the grouped direct loop.
In the VM four domains gave the lowest median and a 2.80×
speedup. Eight had the fastest individual sample in the VM,
but took 7% longer than four in the median paired comparison.
The VM results at those two counts overlap. Use measurements
on the intended deployment to choose the worker count.

## Reproduce

From the checkout, use the [pinned AnTT tools](../../GUIDE.md#configure-antt-once),
the OxCaml switch and the installed Aurox 0.3.0 library. Reserve
eight available domains. Use a new output directory for every
experiment.

```sh
set -eu
export PATH="$PWD/_build/install/default/bin:$PATH"
export PYTHONPATH="$PWD/vox"
export LEANOX_MAX_DOMAINS=8
out=$(mktemp -d "${TMPDIR:-/tmp}/vox-bounds.XXXXXXXX")
python3 -B benchmarks/programs/build_cost.py "$out/build.json" \
  --program cursor --rounds 10
for program in cursor grouped; do
  python3 -B benchmarks/programs/trees.py "$out/$program.json" \
    --program "$program" --rounds 12 --runs 16
done
```
