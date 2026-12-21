# Does the parallel limiter preserve the samples?

Start with [the direct version](limiter.ml). Give it an
ordered pair of limits. Clipping a sample to that interval
has a simple property. The answer must lie between the limits.
But replacing every sample with the lower limit also has
that property.

Use `[@@vox.same_as direct]` on `limit`. This checks the
length and exact value at every position against the direct
implementation. A second function called `audit` must return
`Some x` if sample `x` changed, and `None` otherwise.
Its reference is `clipped`. Use [the interface](limiter.mli)
to make both comparisons visible to callers.

From the repository root, with the development `vox`
on your path, run these commands.

```sh
vox check examples/limiter/limiter.ml
vox model examples/limiter/limiter.ml --goal limit
make vox-limiter JOBS=4
```

[The installed tests](check.py) check the result rules,
break two functions and replay them on a single sample.
They try the wrong domain, a different element type and
a stale proof. A Boolean comparison also uses a handwritten
proof of the result at one position.

[The independent oracle](tests/native.ml) uses distances
in a wider integer type to choose the closer endpoint.
It exercises both extremes of the signed input, limits
that coincide, an empty array, partial batches and every
tested pool capacity. The callers check the precondition
before using the function.

The direct version is part of the specification. A shared
mistake in both implementations can still pass this
comparison. Keep independent tests of what the caller
actually needs.

[Compare the running times](../../benchmarks/programs/LIMITER.md).
The benchmark checks the output of the direct and parallel
implementations against fixed limits on the same input.
