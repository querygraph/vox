# Which callers relied on the price I just changed?

The [price list](price.ml) promises that a line costs at
most 50 cents an item. The [cart](cart.ml) adds two lines.
The [checkout](checkout.ml) accepts any order when the
customer has 100 dollars, because two full lines cost at
most that much. The [receipt](receipt.ml) uses both the
cart and the price list.

Each file is proved once. A caller sees the
[rule](price.mli) of a library and its predicates. It
never sees how the library computes the answer.

```sh
vox check . --summary --review Price.line
```

Vox lists the callers of `Price.line`. `Cart.total` relies
on it directly. `Checkout.pay` and `Receipt.saving` rely
on the cart.

**Change an implementation.** In `price.ml`, replace 45
with 40 and check again. The summary says `recompiled,
same proof` for the other three modules. Their native
code can contain the new price, so Vox compiled them
again. Both kernels had already checked the same AnTT.

**Change the rule.** Replace 45 with 55 and both uses of
50 with 60. The price list keeps its new promise and the
cart still adds two of them. The failure is in
`checkout.ml`. Two full lines can now cost 110 dollars.

Restore the prices, or raise the balance in `ready`.

[vox.project.json](vox.project.json) gives each module the
libraries it calls. Vox reports a cycle with the files
that form it.

From the repository root, run `make vox-checkout JOBS=4`.
[check.py](check.py) makes each of these changes. The
[native client](tests/native.ml) tries 20,402 orders. The
[mixer](tests/mixer/) does the same for a parallel worker and
generic array functions.
