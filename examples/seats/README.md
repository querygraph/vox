# Can I prove a search tree?

[Follow the exercise](../../GUIDE.md#can-i-prove-a-search-tree),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/seats
vox check seats.ml
dir=$(vox build seats.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/seats.cmx" main.ml -o seats &&
./seats
```

```text
seat 8 taken
seat 9 free
```

[The program](seats.ml) keeps the seats that are taken in a tree with
the smaller numbers on the left. Vox proves that a new seat keeps the
order, can be found, and changes no other seat.
[The second one](prices.ml) sorts a shopping list by price. The
[test](test.t) breaks both.
