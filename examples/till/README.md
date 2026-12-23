# Can two functions call each other?

[Follow the exercise](../../GUIDE.md#can-two-functions-call-each-other),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/till
vox check till.ml
dir=$(vox build till.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/till.cmx" main.ml -o till &&
./till
```

```text
570
250
```

In [the program](till.ml), `full` and `half` call each other, and
both also call themselves. The [test](test.t) breaks
their rules in several ways. It also has functions on trees,
three functions in a circle, and rules in a `.mli` file.
