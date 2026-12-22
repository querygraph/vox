# Will CI catch a missing promise?

[Rate](rate.mli) gives free shipping on a subtotal of
5,000 cents or more. [Cart](cart.ml) declines negative
amounts. It asks the library for the fee on valid inputs.
Require both public rules in a build, from this directory.

```sh
vox check . --summary \
  --expect 'Rate.quote requires valid ensures standard' \
  --expect 'Cart.handles check'
```

[Try dropping the rule](../../GUIDE.md#can-ci-catch-a-deleted-contract).
Five functions can still have direct proofs after that edit.
The expectation detects the changed contract. Review the
predicates themselves when their definitions change.

From the repository root, run `make vox-postage JOBS=4`.
The [installed checks](check.py) verify each context,
reject a changed domain and a missing result, find a fee
of 499 cents on 5,000 and accept a different implementation.
The [native client](tests/native.ml) compares 18,434 prices.

[Measure 262,144 requests](../../benchmarks/programs/POSTAGE.md).
Compare valid orders with a mix of orders and negative amounts.
