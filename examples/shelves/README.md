# Can I write a loop?

[Follow the exercise](../../GUIDE.md#can-i-write-a-loop),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/shelves
vox check shelves.ml
dir=$(vox build shelves.ml) &&
ocamlopt.opt -O3 -args0 "$dir/link.args0" main.ml -o shelves &&
./shelves
```

```text
1949 goes to place 1
2 copies
The newest is from 1984
```

[The program](shelves.ml) has a `while`, a `for` and a
`List.iter`, with references. The [test](test.t) breaks each of
them, tries more loops, and compares the compiled program with
the functions of `List`.
