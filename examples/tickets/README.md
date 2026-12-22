# Which error comes first?

The [public functions](tickets.mli) validate data before
the scheduler sees any settings. [Their implementation](tickets.ml)
checks one or two labels and keeps the worker private.
All three accept the same data.

[Try the lesson](../../GUIDE.md#which-error-comes-first)
or run `make vox-tickets JOBS=4`. The [installed
checks](check.py) compare native objects, challenge the
argument order and run [a small caller](main.ml). The
[native test](tests/native.ml) checks 1,247 calls per
capacity. It includes invalid jobs and grain together,
an empty input and both signed limits.

[Time two grain sizes](../../benchmarks/programs/TICKETS.md)
on complete batches with caller-supplied settings.
