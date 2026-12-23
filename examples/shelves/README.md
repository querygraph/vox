# Can I write a loop?

[Follow the exercise](../../GUIDE.md#can-i-write-a-loop),
or configure [AnTT](../../GUIDE.md#configure-antt-once)
and start at the repository root.

```sh
export PATH="$PWD/_build/install/default/bin:$PATH"
cd examples/shelves
vox check shelves.ml
dir=$(vox build shelves.ml) &&
ocamlopt.opt -O3 -I "$dir" "$dir/shelves.cmx" main.ml -o shelves &&
./shelves
```

```text
1949 goes to place 1
2 copies
The newest is from 1984
4 bookends
```

[The program](shelves.ml) has a `while`, a `for` and a
`List.iter`, with references. Only the last loop needs an
invariant. The [test](test.t) breaks them, tries more loops, and compares the compiled program with
the functions of `List`.
