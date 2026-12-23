# Can I put modules in one file?

[Follow the exercise](../../GUIDE.md#can-i-put-modules-in-one-file),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/oven
vox check oven.ml
dir=$(vox build oven.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/oven.cmx" main.ml -o oven &&
./oven
```

```text
Put it in
8 minutes
```

[The program](oven.ml) has two modules, each with a type `t`.
The [test](test.t) also tries modules in modules, `open`, other
names for a module and equal constructors. It puts a whole
file in a module and expects the same AnTT.
