# Can I use the functions of List?

[Follow the exercise](../../GUIDE.md#can-i-use-the-functions-of-list),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/basket
vox check basket.ml
dir=$(vox build basket.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/basket.cmx" main.ml -o basket &&
./basket
```

```text
bread
olives
900 cents
```

[The program](basket.ml) uses `List.filter`, `List.fold_left`,
`List.map` and `List.length`. The [test](test.t) tries the
others too, with functions that call themselves inside another
function. It makes three mistakes, and compares the
compiled program with a loop.
