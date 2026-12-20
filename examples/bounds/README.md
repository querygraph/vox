## Integers and array bounds

Start with [this complete `counter.ml`](counter.ml).

```ocaml
let advance i = if i < max_int then i + 1 else i
let forward i = i <= advance i [@@vox.check]
```

With the development command on your path and
[AnTT configured](../../GUIDE.md#configure-antt-once), run

```sh
vox model counter.ml
vox prove counter.ml --out checked
vox verify --module counter.ml checked
```

Vox requests a safety proof for `advance` on its own. The
`[@@vox.check]` asks for a second proof that `forward` always
returns true. In `checked/Code.antt` look for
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

## Follow an index twice

[The second module](arrays.ml) can be checked independently.

```sh
vox prove arrays.ml --out checked-arrays
vox verify --module arrays.ml checked-arrays
```

`lookup` returns −1 on a miss. In `follow`, a value from the table
becomes the next index. The guard has to work a second time even
when the first read succeeded. In `same_tag` the two reads happen
*before* the comparison that can establish equality of the indices.
They must agree on equal indices because the array is immutable.
Equal indices into different arrays have no such guarantee.

Read `safe_with_sentinel` in `checked-arrays/Code.antt`. One extra
premise says that even the maximum array length plus one fits.
Vox checks that relation against the reported target. A machine
where the maximum array length equals `max_int` would fail this
check. The other four proofs do not require that extra premise.

## Finish an open goal in AnTT

Copy [choice.ml](choice.ml) alone into a blank directory. If the
selected flag is set and the index can only be zero or one, one
of those two flags must be set. The automatic search can check
both index bounds. It still needs help with the case split.

```sh
vox prove choice.ml --out first-attempt
vox model choice.ml --goal covered >choice.antt
vox prove choice.ml --out unfinished
```

The first attempt reports V302. The second shows the AnTT context
at the `?`. Both exit with status 1. The generated goal includes
the machine bounds, all input conditions and the requirement that
`covered` return true. Write a term for that goal in `choice.antt`.
[The complete answer](choice.antt) uses `total i z` to split at zero.
In one case the selected index is zero. In the other it is one.
`sameCell` and `transportBit` carry the observation to that slot.

```sh
vox prove choice.ml --out complete
vox verify --module choice.ml complete
```

Keep `proof_covered : Code.Goal_covered`. This supplies a proof of
the generated statement. Both kernels check it and Vox requires the
entire type to match. Adding an assumption to that declaration fails.
A separate `law_covered` may ask for a different theorem. It cannot
discharge this obligation. `vox diagnose` and the editor can see
that the proof was supplied. Use `vox prove` for the kernel check.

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
parameters, options of these scalars and immutable arrays of
either. See [optional readings](../optional/) for construction,
exhaustive matches and polymorphic calls. This program uses
strict bindings, short-circuit operators, signed comparisons,
unit shifts, `Iarray.length` and `Iarray.get`. See [signed
arithmetic](../arithmetic/) for larger literals and sums of two
variables. Mixing arithmetic with recursive data needs further
translation rules.

Each checked execution path consumes a case from `--cases`. The
default budget is 4,096. An unsupported program, exhausted search
or failed proof produces no linkable result. See
[the trusted assumptions](../../ARCHITECTURE.md#signed-arithmetic-and-immutable-reads).
