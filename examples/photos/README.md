# Can a checked caller reuse my pool?

The [photos library](photos.ml) applies one rule to a direct
map, a fresh parallel call and a call that reuses a pool.
Every [public call](photos.mli) checks all pixels before
computing a negative. The caller keeps the pool on the
coordinator inside `with_pool`, with no overlapping batches.

[Try the lesson](../../GUIDE.md#can-a-checked-caller-reuse-my-pool)
or run `make vox-photos JOBS=4` in the repository environment.
The [installed checks](check.py) compare native objects,
run a [client](main.ml), reject six broken edits and
check 219 calls per capacity against [an independent
bitwise implementation](tests/native.ml).

[Time a sequence of negatives](../../benchmarks/programs/PHOTOS.md).
Compare the cost of starting and reusing workers.
