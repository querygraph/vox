# A photo negative without a temporary array

[Start with the loop](negative.ml). It fills a private array,
using black for values above 255 and white for values below 0.
A map clamps the input first. A parallel worker clamps below
zero twice, once on the input and once on the result.

[All three functions](negative.mli) return the same length
and the same value at each position. The two comparisons
name the original loop. It never runs inside either of the
replacements.

In the repository environment, run `make vox-negative JOBS=4`.
[The installed check](check.py) verifies the two direct
functions on their own, links the pool separately, tests
a handwritten comparison and changes one pixel. For
`[: 0; -1 :]` the incorrect map returns 254 instead of 255
at index 1. [The native test](tests/native.ml) compares
all three versions with an independent 64-bit calculation.

[Try the refactoring from scratch](../../GUIDE.md#can-i-replace-a-loop-without-changing-a-single-pixel).

[Measure the private array, the map and the pool](../../benchmarks/programs/NEGATIVE.md).
All three run on exactly the same pixels.
