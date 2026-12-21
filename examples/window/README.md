# Which readings should remain visible?

Use [the walk-through](../../GUIDE.md#can-i-check-the-loop-i-already-have)
to start with just `Iarray.map`, `Iarray.mapi` and `Iarray.init`.
Each version accepts an immutable array of signed readings.
Replace negative readings by zero. In the last three
functions also blank all positions outside the most recent
`n`. Require `n >= 0`.

From the repository root with the development `vox` command
on your path, run the following.

```sh
vox check examples/window/window.ml
vox model examples/window/window.ml --goal recent
vox model examples/window/window.ml --goal together
make vox-window JOBS=4
```

[The signature](window.mli) gives the same precondition
and result predicate to `recent`, `positions` and `together`.
In [the program](window.ml) the test subtracts the window
width from the length. The contract subtracts the position
instead. [An independent test](tests/native.ml) walks the
array backwards. It never needs either subtraction.

[The installed checks](check.py) also try the direct part
without Aurox. They use a function from a second module,
complete a proof by hand and replay four failures. They
reject changes to the model, source, native code, signature
and evidence. When the pool is present, both kernels check
eight client statements and 24 scheduler statements.

The statements assume that the arrays remain immutable and
allocation succeeds. For the standard library, Vox assumes
the usual relation between a callback at an index and the
result at that index. For the pool it also checks the
scheduler against its published assumptions. The display
and test drivers are ordinary native callers outside those
proofs.

[Time all three checked versions](../../benchmarks/programs/WINDOW.md).
The measured window keeps the last 100,000 of 262,144 readings.
The driver knows the first position to keep in advance.
