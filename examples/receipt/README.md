# Can records, options and choices nest?

[Follow the exercise](../../GUIDE.md#can-records-options-and-choices-nest),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/receipt
vox check receipt.ml
dir=$(vox build receipt.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/receipt.cmx" main.ml -o receipt &&
./receipt
```

```text
450 becomes 0 and saves 450
1999 becomes 1000 and saves 999
300 becomes 0 and saves 300
```

[The receipt](receipt.ml) has lines with a price and
perhaps a discount, which takes off half or an amount.
`bill` returns two numbers, and `adds_up` says how they
belong together. The [test](test.t) breaks each part of it,
and compares the compiled program with a table of 3,854 lines.
