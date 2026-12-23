# What was wrong with that order?

[Follow the exercise](../../GUIDE.md#what-was-wrong-with-that-order),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/pizza
vox check pizza.ml
dir=$(vox build pizza.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/pizza.cmx" main.ml -o pizza &&
./pizza
```

```text
Bake 5 for table 3
2 too many
Which table?
Ready in 30 minutes
```

[The kitchen](pizza.ml) answers each order with a ticket or a
reason, and its rule says that the reason is true. The
functions come from `Result` and `Option`. The [test](test.t)
makes four mistakes, and compares the compiled program with
a direct answer for small and extreme orders.
