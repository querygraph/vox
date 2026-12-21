# A temperature limit that does not depend on the scheduler

[Try the example from a blank directory](../../GUIDE.md#what-if-both-settings-are-wrong).
The [program](heat.ml) compares each reading with a limit.
A reading at the limit is fine. Use the same [predicate](heat.mli)
with an immutable map, a parallel initializer and three
different range calls.

The range call checks the grain first because the number
of ranges determines the size of the initializer it calls.
The initializer checks jobs first. The [sample caller](main.ml)
shows the two different exceptions for zero jobs and a grain
of zero, even when the array is empty.

Run `make vox-heat JOBS=4` in the repository environment.
The [installed tests](check.py) reject switched arguments,
replay out-of-bounds reads with just one label and exercise
a handwritten proof. [The native test](tests/native.ml) tries
896 schedules at each of four capacities, including both
machine limits and incomplete final ranges.

[Compare literal and caller-supplied settings](../../benchmarks/programs/HEAT.md).
Both use the same pool size and the same 256-reading ranges.
