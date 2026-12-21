# A worker of your own

[Follow the new chapter](../../GUIDE.md#put-the-parallel-call-in-your-module)
from an empty directory. Vox 0.4.0 takes ordinary
OxCaml source and builds the scheduler it needs. Use the
[compiler and AnTT setup](../../GUIDE.md#configure-antt-once) from
the Guide. From the repository root, run

```sh
export PATH="$PWD/aurox:$PATH"
make vox-parallel JOBS=4
```

The installed test runs in an empty project. It fails if Lean,
Lake or leanchecker runs. The two clients use the same scheduler,
including when linked together. The runtime never loads either
prover.

## Three ways to ask for a proof

| Source | Who writes the proof? | What is checked? |
| --- | --- | --- |
| [samples.ml](samples.ml) | Vox | Safe signed steps and reads. Each batch agrees with the sequential traversal, including the first error. |
| [samples.mli](samples.mli) | Vox for `monotone`, the author for `copy` | A marked Boolean batch must succeed with all answers true. A named law must refer to the program in the implementation. |
| [samples.antt](samples.antt) | The author | For any element type and any live position, the copied element equals the input cell. |
| [pair.ml](pair.ml), [pair.antt](pair.antt) | The author completes an open goal | A worker that finds the selected switch on can show one of two switches is on. Vox lifts this to the whole batch. |

Vox can prove [the implementation alone](samples.ml). In that case
the Boolean function is checked for safety. Its truth is an extra
request in the public interface. A caller that wants the stronger
guarantees should keep all three files together.

## Run the checked object

From the repository root, create a fresh directory to keep compiler
products out of the checkout.

```sh
project=$(mktemp -d "${TMPDIR:-/tmp}/vox-samples.XXXXXXXX")
cp examples/parallel/samples.* examples/parallel/main.ml "$project/"
cd "$project"
vox model samples.ml
vox prove samples.ml --out checked
vox verify --module samples.ml checked
ocamlopt.opt -O3 -I checked checked/aurox.cmx \
  checked/aurox__Parallel.cmx checked/samples.cmx main.ml -o run
for n in 1 2 4 8; do LEANOX_MAX_DOMAINS=$n ./run; done
cd -
```

Each run prints

```text
first 42, last at limit true
negative reading
missing reading
```

The compiled program in [main.ml](main.ml) supplies the failures at
positions 70 and 513 in both orders. Each run uses fresh domains,
up to the requested count and the runtime's capacity. The
[second caller](tests/native.ml) exercises empty, short and long
inputs, two names for one immutable array, a shorter second array,
values at machine limits and both integer and string elements.

[Compare native times and proof cost](../../benchmarks/programs/CALLBACKS.md).
For these operations, one domain was faster than any of the
fresh parallel configurations on both hosts.

## Reproduce a hidden overflow

```sh
vox diagnose --module examples/parallel/limits.ml --run
```

Expect status 1 and `V110`. The error at index zero can hide
overflow at index one. The safety proof has to cover every position
that might execute. Inspect `fault.position`, `firstFailure`,
`observed` and `native` in the diagnostic data with `--json`.
The native check evaluates the addition separately and calls the
unmodified function.

See [the translation and assumptions](../../ARCHITECTURE.md#parallel-callbacks)
for the precise boundary. This example uses inline or fresh
workers. [Reusing workers](../pools/) requires an explicit pool
parameter. Cancellation and mutation of captured data remain
outside the checked fragment.
