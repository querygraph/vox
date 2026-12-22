# Can I hide the precondition?

[Check the public calls](../../GUIDE.md#can-i-hide-the-precondition)
in [intake.ml](intake.ml). Both functions in
[the interface](intake.mli) accept every input.
Validation is explicit. Only a successful check
leads to a call to a private worker.

Run `make vox-intake JOBS=4` in the repository environment.
The [installed check](check.py) proves the calls, checks
the report, tests incorrect branches and arguments
and compares the native objects to an ordinary build.
Try [the caller](main.ml) or compare 13,237 calls to
an independent list implementation in [the native
test](tests/native.ml).

[Time a public call](../../benchmarks/programs/INTAKE.md)
on complete and incomplete batches.
