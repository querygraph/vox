# Would a proof let an adult ride for free?

[The ticket library](fare.ml) charges 250 cents for ages
12 through 64. The [gate](gate.ml) refuses negative ages.
From this directory, inspect all definitions that decide
whether a price is correct.

```sh
vox check . --summary --review Fare.ticket
```

Read the listed helpers, including `standard`. Save the
printed `--review Fare.ticket=…` argument in the build
script when the rule is satisfactory. Keep the approved
digest when checking the next change. To compare the
typed terms, read the `reviews` section of `--json`.

[Try changing the rule](../../GUIDE.md#has-the-promise-itself-changed).
The [test](check.py) tries a new algorithm, a new domain,
an unconditional result and a zero price made possible
by a change to a private helper. A build can reject a
weaker rule even if its name is unchanged.

From the repository root, run `make vox-fares JOBS=4`.
The [native client](tests/native.ml) compares 11,003
ages with an independent calculation.

[Measure a review](../../benchmarks/programs/FARES.md).
Compare it with asking for the same rule by name.
