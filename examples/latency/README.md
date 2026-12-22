# Which request was slow first?

[Try the lesson](../../GUIDE.md#which-request-was-slow-first).
The [service monitor](timings.ml) uses the ordinary
`Iarray.find_index` operation. It keeps a request that
took exactly its budget out of the list of violations.
The [interface](timings.mli) names the Boolean rule.

A result of `Some i` includes the guarantee that every
earlier request met its budget. A result of `None` covers
every request. See what happens if the test in `slow`
changes from `>` to `>=` but the rule stays the same.

In the repository environment run `make vox-latency JOBS=4`.
The [installed client](check.py) checks both kernels,
the signature and a one-position proof. It also tests
two wrong answers and an unreachable mismatch. The
[native test](tests/native.ml) compares 27,447 answers
with an independent scan from the end of the array.
The [simple caller](main.ml) links without Aurox.

[Measure two workloads](../../benchmarks/programs/LATENCY.md)
with the same checked search and an outer batch of
1,024 independent request histories.
