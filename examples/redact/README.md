# Can a type have a list of itself?

[Follow the exercise](../../GUIDE.md#can-a-type-have-a-list-of-itself),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/redact
vox check redact.ml
dir=$(vox build redact.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/redact.cmx" main.ml -o redact &&
./redact
```

```text
[{"name": 1, "password": null}, {"email": [{"name": 2, "password": null}]}]
```

In [the program](redact.ml), a JSON value can have lists of others inside.
Vox proves that no password is left, whatever the value is. The [test](test.t)
forgets a part of the work, and it has more types like this one.
