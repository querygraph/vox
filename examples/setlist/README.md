# Can Vox check a function on a list?

[Follow the exercise](../../GUIDE.md#can-vox-check-a-function-on-a-list),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/setlist
vox check setlist.ml
dir=$(vox build setlist.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/setlist.cmx" main.ml -o setlist &&
./setlist
```

```text
Opening
Slow dance
Encore
```

[The program](setlist.ml) picks songs for a show of an hour. Its
rule says that they fit, for any list of songs. The [test](test.t)
also sorts a list, cleans up a list of orders and adds to a
search tree. It makes four mistakes, and compares the
compiled program with a loop.
