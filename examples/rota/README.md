# What about a case that can't happen?

[Follow the exercise](../../GUIDE.md#what-about-a-case-that-cant-happen),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/rota
vox check rota.ml
dir=$(vox build rota.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/rota.cmx" main.ml -o rota &&
./rota
```

```text
Ines
6 hours on day 12
```

[The program](rota.ml) raises an exception in two places, and
Vox proves that it never gets there. The [test](test.t) lets
it get there, with each way to raise one, and compares the
compiled program with a table.
