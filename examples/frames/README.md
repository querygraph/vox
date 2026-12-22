# Can I accept this whole batch?

[Work through the example](../../GUIDE.md#can-i-accept-this-whole-batch).
The [frame checker](frames.ml) uses `Iarray.for_all`
and `Iarray.exists` to check a batch of sizes. Each
test has a rule in the [signature](frames.mli).
The [caller](main.ml) tries both a batch of length
zero and a frame of size zero.

In the repository environment run `make vox-frames JOBS=4`.
The [installed tests](check.py) replay a wrong answer,
exercise a failed operation and check a handwritten
proof. The [native tests](tests/native.ml) compare
43,131 answers, including repeated sizes, missing
readings and both machine limits.

[Compare the two validations](../../benchmarks/programs/FRAMES.md)
with an outer driver that checks the answers for
1,024 inputs in every batch.
