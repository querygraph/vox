# Which offer should I take?

[Write the two searches](../../GUIDE.md#which-offer-should-i-take).
The [implementation](quotes.ml) returns the price or
the position of the first valid offer within budget.
The [public interface](quotes.mli) gives both the same
precondition and the same criterion. The [caller](main.ml)
also asks if a supplier has withdrawn a quote.

In the repository environment, run `make vox-offers JOBS=4`.
The [installed checks](check.py) cover both kernels,
the typed signature, native replay and a handwritten
proof. Try different prices at competing positions
and the same price at two positions. The [native
tests](tests/native.ml) compare 27,447 answers with
an independent list of eligible offers.

[Compare two ways to retrieve a price](../../benchmarks/programs/OFFERS.md)
across a mixed batch of 1,024 independent queues.
