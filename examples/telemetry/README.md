# Will the complete batch reach the caller?

[Check the caller](../../GUIDE.md#can-a-parallel-call-hide-the-precondition)
and the parallel operation together. Two [public functions](telemetry.mli)
accept an immutable snapshot of optional readings.
The [implementation](telemetry.ml) validates the snapshot
once per call. Both results obey the same rule. Only
the parallel version must also justify publication
for every allowed schedule.

Run `make vox-telemetry JOBS=4` in the repository
environment. The [installed check](check.py) compares
native objects, runs a [caller](main.ml), checks the
reported proofs and rejects four broken implementations.
The [native test](tests/native.ml) compares both calls
to lists at four capacities, including partial chunks
and integer limits.

[Compare both public calls](../../benchmarks/programs/TELEMETRY.md)
when all readings are present and when only the last
one is missing.
