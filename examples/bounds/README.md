## Integers and array bounds

Start with this complete `counter.ml`.

```ocaml
let advance i = if i < max_int then i + 1 else i
```

With the development command on your path and
[AnTT configured](../../GUIDE.md#configure-antt-once), run

```sh
vox model counter.ml
vox prove counter.ml --out checked
vox verify --module counter.ml checked
```

No proof marker is needed. In `checked/Code.antt` look for
`advance` and `safe_advance`. The former turns a desired result
property into obligations. The latter proves that every executed
step and the result fit the signed range. This includes the
case where the input already equals the largest integer. The
machine semantics are in `checked/Code/Machine.antt`. The signed
width and immutable array limit are in `checked/result.json`.

## State a stronger result

From this directory run

```sh
vox prove cursor.ml --out checked-cursor
vox verify --module cursor.ml checked-cursor
```

[The module](cursor.ml) and its [signature](cursor.mli) ask for
eight proofs. Vox constructs seven. Two establish Boolean
properties written in OxCaml. The others check operations including
the private `previous`. The [eighth](cursor.antt) is handwritten.
It proves that `advance` moves from `i` to a value between `i` and
`i + 1`, still below or at the target ceiling. The upper bound in
the statement is a mathematical integer. The OxCaml expression
`i + 1` can only execute when there is room.

In `next` there are three separate obligations of interest.
Subtracting one from the array length must be safe, including
for the empty array. Incrementing the supplied index must be safe
on the selected branch. The new index must be in bounds on the
particular array that is read.

`cycle` requests wrapping at the limit with `[@vox.wrap]`. The
round-trip theorem includes both endpoints. Remove the marker
or weaken the guard in `advance` to `i <= max_int`. The native
compiler can still build the code, but a fresh proof fails.

## Reproduce an overflow

From any directory with the development `vox` on your path, use an
unsaved buffer to make an error intentional.

```sh
echo 'let bad i = i + 1 - 1 = i [@@vox.check]' |
  vox diagnose --module bad.ml --stdin --run
```

Expect status 1 and `V110` pointing to the first addition.
With `i = max_int` the native equality returns true, even though
the addition wraps. A checked step promises to stay in range.
An equality of final results cannot make that promise for it.

Without `--run` the diagnostic rechecks the witness in the typed
expression. With it, Vox also links the original object, calls
the exported function and compares its result or exception. It
runs a separate native check of the reported operands for an
overflow. The optimizer can eliminate an unused intermediate
from the actual function. Use `--run` only with trusted code.
Add `--json` for input values, source span, target, violated
condition and result. Large diagnostic integers are decimal
strings to preserve every bit in an editor.

From the repository root run `make vox-bounds JOBS=4` for
the installed package test. It compiles [a parallel driver](main.ml)
against the checked object and compares with wider arithmetic on
65,536 inputs. It also checks failures, release evidence and the
native results for eight counterexamples.

## Scope

This example uses one compilation unit with an optional signature
and companion. Arguments can be signed integers, Booleans, type
parameters and immutable arrays of those scalars. Return a scalar.
Use variables, strict local bindings, `if`, short-circuit operators,
signed comparisons, unit shifts, `Iarray.length`, `Iarray.get`
and earlier local functions at their original types. This first
version uses literals −1, 0 and 1, plus `min_int` and `max_int`.
Mixing these operations with recursive data, patterns or separate
providers needs more translation rules.

Each checked execution path consumes a case from `--cases`. The
default budget is 4,096. An unsupported program, exhausted search
or failed proof produces no linkable result. See
[the trusted assumptions](../../ARCHITECTURE.md#signed-arithmetic-and-immutable-reads).
