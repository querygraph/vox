# Can two files share a type?

[Follow the exercise](../../GUIDE.md#can-two-files-share-a-type),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/accounts
vox check .
dir=$(vox build .) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o accounts &&
./accounts
```

```text
Ada has 70 left
Ben has 20 left
Cy has 100 left
```

[The account](account.ml) has a type and the condition for
a payment. [The till](till.ml) opens it, uses its type and
proves a rule about the whole payment.

Take `not account.frozen &&` out of `can_pay`. The account
still passes its own check, and Vox shows an account that
the till treats unfairly. The [test](test.t) tries more
faults and all pairs of ten prices and balances.
