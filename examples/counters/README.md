# Can one check protect every worker?

[Check all counters](../../GUIDE.md#can-one-check-protect-every-worker)
before incrementing them. The [public interface](counters.mli)
requires the same validation for a direct and a parallel
call. The [implementation](counters.ml) uses an ordinary
`Iarray.for_all` as the guard. It also demonstrates how
to read optional inputs safely.

Run `make vox-counters JOBS=4` in the repository environment.
The [installed checks](check.py) compare the native
objects, run 880 guarded batches per capacity, check
a [caller](main.ml) and replay both a weak precondition
and a different worker. Try the [native tests](tests/native.ml)
for the empty input and the integer limits. The input
is immutable. A guard on an old snapshot says nothing
about a later result.

[Compare validation once and on every call](../../benchmarks/programs/COUNTERS.md)
with 262,144 counters in an immutable snapshot.
